import { eq } from "drizzle-orm";
import type { Db } from "@/lib/db";
import { extractionJobs } from "@/lib/db/schema";
import { planOf } from "@/lib/billing/plans";
import { env } from "@/lib/env";
import { ApiError } from "@/lib/http";
import { jobId as newJobId } from "@/lib/ids";
import { log } from "@/lib/logger";
import { recognizeWithFallback } from "@/lib/ocr";
import { GLOBAL_LIMITS } from "@/lib/billing/plans";
import { chargeCredits, refundCredits, type Bucket } from "@/lib/quota/credits";
import { assertDailyBudget } from "@/lib/quota/rate-limit";
import { deleteObject, putObject } from "@/lib/storage";
import { refineWithLlm } from "./llm";
import { normalizeInvoice, type ExtractedInvoice } from "./normalize";

export const ALLOWED_MIME = new Set([
  "image/jpeg",
  "image/png",
  "image/webp",
  "image/heic",
  "application/pdf",
]);

export interface ExtractInputFile {
  bytes: Uint8Array;
  mime: string;
  name: string;
}

export interface ExtractionOutcome {
  jobId: string;
  invoice: ExtractedInvoice;
  provider: string;
  latencyMs: number;
  costMicros: number;
  creditsCharged: number;
}

/**
 * 一次提取的完整生命周期（同步执行，便于 MVP 直接返回结果）：
 * 校验 → 预算闸门 → 扣点 → 落库 job(queued) → OCR → 归一 → (可选 LLM) → 落结果 → 删原件
 * 失败路径会退回点数并把 job 标为 failed，保证「不计费」。
 */
export async function runExtraction(params: {
  db: Db;
  channel: "api" | "demo";
  userId?: string | null;
  apiKeyId?: string | null;
  plan?: string;
  charge: boolean;
  file: ExtractInputFile;
}): Promise<ExtractionOutcome> {
  const { db, file } = params;
  const plan = planOf(params.plan);
  const maxBytes = Math.min(plan.maxFileMb, GLOBAL_LIMITS.maxFileMb) * 1024 * 1024;

  if (!ALLOWED_MIME.has(file.mime)) {
    throw new ApiError(
      "unsupported_media_type",
      `不支持的文件类型 ${file.mime}，支持 JPEG/PNG/WebP/HEIC/PDF`,
    );
  }
  if (file.bytes.length === 0) throw new ApiError("bad_request", "文件为空");
  if (file.bytes.length > maxBytes) {
    throw new ApiError("payload_too_large", `文件超过 ${maxBytes / 1024 / 1024}MB 上限`);
  }

  await assertDailyBudget(db);

  const id = newJobId();
  let bucket: Bucket | undefined;

  if (params.charge && params.userId) {
    const charged = await chargeCredits(db, params.userId, { amount: 1, jobId: id, reason: "extraction" });
    bucket = charged.bucket;
  }

  await db.insert(extractionJobs).values({
    id,
    userId: params.userId ?? null,
    apiKeyId: params.apiKeyId ?? null,
    channel: params.channel,
    sourceType: "upload",
    mimeType: file.mime,
    sizeBytes: file.bytes.length,
    status: "processing",
    creditsCharged: params.charge ? 1 : 0,
  });

  const started = Date.now();
  let storedKey: string | null = null;

  try {
    if (env().KEEP_ORIGINAL) {
      const ext = file.mime === "application/pdf" ? "pdf" : file.mime.split("/")[1];
      const stored = await putObject(`in/${id}.${ext}`, file.bytes, file.mime);
      storedKey = stored.key;
    }

    const raw = await recognizeWithFallback({ bytes: file.bytes, mime: file.mime, fileName: file.name });
    let invoice = normalizeInvoice(raw);
    let costMicros = raw.costMicros;

    const refined = await refineWithLlm(invoice, raw.text);
    invoice = refined.invoice;
    costMicros += refined.costMicros;

    const latencyMs = Date.now() - started;

    await db
      .update(extractionJobs)
      .set({
        status: "succeeded",
        provider: raw.provider,
        docType: invoice.doc_type,
        confidence: invoice.confidence,
        result: invoice,
        warnings: invoice.warnings,
        latencyMs,
        costMicros,
        storageKey: storedKey,
        finishedAt: new Date(),
      })
      .where(eq(extractionJobs.id, id));

    log.info("extract.succeeded", {
      job_id: id,
      channel: params.channel,
      provider: raw.provider,
      confidence: invoice.confidence,
      latency_ms: latencyMs,
      cost_micros: costMicros,
    });

    return {
      jobId: id,
      invoice,
      provider: raw.provider,
      latencyMs,
      costMicros,
      creditsCharged: params.charge ? 1 : 0,
    };
  } catch (err) {
    const message = err instanceof Error ? err.message : String(err);
    log.error("extract.failed", { job_id: id, error: message });

    if (params.charge && params.userId) {
      await refundCredits(db, params.userId, { amount: 1, jobId: id, bucket }).catch((e) =>
        log.error("refund.failed", { job_id: id, error: e instanceof Error ? e.message : String(e) }),
      );
    }

    await db
      .update(extractionJobs)
      .set({
        status: "failed",
        errorCode: "provider_error",
        errorMessage: message.slice(0, 500),
        latencyMs: Date.now() - started,
        storageKey: storedKey,
        finishedAt: new Date(),
        creditsCharged: 0,
      })
      .where(eq(extractionJobs.id, id));

    throw new ApiError("provider_error", "OCR 识别失败，本次未扣点数，请重试或换一张更清晰的图片。", {
      job_id: id,
    });
  } finally {
    if (storedKey && !env().KEEP_ORIGINAL) {
      await deleteObject(storedKey).catch((e) =>
        log.warn("storage.delete_failed", { key: storedKey, error: e instanceof Error ? e.message : String(e) }),
      );
    }
  }
}
