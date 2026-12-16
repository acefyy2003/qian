import { getDb } from "@/lib/db";
import { authenticate } from "@/lib/auth/api-key";
import { planOf } from "@/lib/billing/plans";
import { runExtraction } from "@/lib/extract/pipeline";
import { errorResponse, json, ApiError } from "@/lib/http";
import { readExtractRequest } from "@/lib/http/extract-input";
import { log } from "@/lib/logger";
import { getBalance } from "@/lib/quota/credits";
import { checkRateLimit } from "@/lib/quota/rate-limit";
import { requestId } from "@/lib/billing/lemonsqueezy";
import type { ExtractedInvoice } from "@/lib/extract/normalize";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

function toApiPayload(invoice: ExtractedInvoice, extra: Record<string, unknown>) {
  return {
    id: extra.job_id,
    status: "succeeded",
    doc_type: invoice.doc_type,
    confidence: invoice.confidence,
    fields: {
      invoice_type: invoice.invoice_type,
      invoice_code: invoice.invoice_code,
      invoice_number: invoice.invoice_number,
      issue_date: invoice.issue_date,
      seller_name: invoice.seller.name,
      seller_tax_id: invoice.seller.tax_id,
      buyer_name: invoice.buyer.name,
      buyer_tax_id: invoice.buyer.tax_id,
      currency: invoice.currency,
      amount_excl_tax: invoice.amount_excl_tax,
      tax_amount: invoice.tax_amount,
      total_amount: invoice.total_amount,
    },
    items: invoice.items,
    warnings: invoice.warnings,
    meta: extra,
  };
}

/**
 * POST /v1/extract
 * 鉴权：Authorization: Bearer qk_live_xxx
 * 入参：multipart/form-data(file) 或 application/json({file_url|file_base64})
 * 出参：结构化发票字段（见 docs/api.md）
 */
export async function POST(req: Request) {
  const rid = requestId();
  const started = Date.now();

  try {
    const db = await getDb();
    const auth = await authenticate(db, req);
    const plan = planOf(auth.plan);

    const rl = await checkRateLimit(db, `api:${auth.apiKeyId}`, plan.ratePerMinute);
    if (!rl.allowed) {
      throw new ApiError("rate_limited", `超过每分钟 ${plan.ratePerMinute} 次调用上限`, {
        limit: rl.limit,
        used: rl.used,
        reset_at: rl.resetAt.toISOString(),
      });
    }

    const file = await readExtractRequest(req);
    const outcome = await runExtraction({
      db,
      channel: "api",
      userId: auth.userId,
      apiKeyId: auth.apiKeyId,
      plan: auth.plan,
      charge: true,
      file,
    });

    const balance = await getBalance(db, auth.userId);
    const payload = toApiPayload(outcome.invoice, {
      job_id: outcome.jobId,
      provider: outcome.provider,
      latency_ms: outcome.latencyMs,
      credits_charged: outcome.creditsCharged,
      credits_remaining: balance.total,
      request_id: rid,
    });

    return json(payload, {
      headers: {
        "X-Request-Id": rid,
        "X-Credits-Remaining": String(balance.total),
        "X-RateLimit-Limit": String(rl.limit),
        "X-RateLimit-Remaining": String(Math.max(0, rl.limit - rl.used)),
      },
    });
  } catch (err) {
    log.warn("api.extract.error", {
      request_id: rid,
      ms: Date.now() - started,
      error: err instanceof Error ? err.message : String(err),
    });
    return errorResponse(err, rid);
  }
}

export async function GET() {
  return json(
    {
      error: {
        code: "bad_request",
        message: "请使用 POST /v1/extract。文档见 /docs/api",
      },
    },
    { status: 405, headers: { Allow: "POST" } },
  );
}
