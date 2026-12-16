import { createHash } from "node:crypto";
import { getDb } from "@/lib/db";
import { toCsv } from "@/lib/extract/export";
import { runExtraction } from "@/lib/extract/pipeline";
import { ApiError, errorResponse, json } from "@/lib/http";
import { readExtractRequest } from "@/lib/http/extract-input";
import { log } from "@/lib/logger";
import { consumeAnonQuota, checkRateLimit } from "@/lib/quota/rate-limit";
import { requestId } from "@/lib/billing/lemonsqueezy";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

function clientIp(req: Request): string {
  const xff = req.headers.get("x-forwarded-for");
  if (xff) return xff.split(",")[0]!.trim();
  return req.headers.get("x-real-ip")?.trim() || "0.0.0.0";
}

/**
 * POST /api/playground/extract —— 免费在线工具页使用。
 * 不扣点数，但按 IP 限流（2 次/分钟、默认 3 次/天），并受全站日预算保护。
 */
export async function POST(req: Request) {
  const rid = requestId();
  try {
    const db = await getDb();
    const ipHash = createHash("sha256")
      .update(`${clientIp(req)}|${process.env.IP_HASH_SALT ?? "qian-demo"}`)
      .digest("hex")
      .slice(0, 32);

    const rl = await checkRateLimit(db, `demo:${ipHash}`, 2);
    if (!rl.allowed) {
      throw new ApiError("rate_limited", "操作太频繁，请 1 分钟后再试。");
    }

    const quota = await consumeAnonQuota(db, ipHash);
    if (!quota.allowed) {
      throw new ApiError("forbidden", "今日免费体验次数已用完，注册后可继续使用，或直接购买点数包。", {
        limit: quota.limit,
      });
    }

    const file = await readExtractRequest(req);
    const outcome = await runExtraction({ db, channel: "demo", charge: false, file });

    return json({
      id: outcome.jobId,
      status: "succeeded",
      invoice: outcome.invoice,
      csv: toCsv([outcome.invoice]),
      meta: {
        provider: outcome.provider,
        latency_ms: outcome.latencyMs,
        demo_used: quota.used,
        demo_limit: quota.limit,
        request_id: rid,
      },
    });
  } catch (err) {
    log.warn("demo.extract.error", { request_id: rid, error: err instanceof Error ? err.message : String(err) });
    return errorResponse(err, rid);
  }
}
