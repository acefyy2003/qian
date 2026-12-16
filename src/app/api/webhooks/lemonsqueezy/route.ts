import { eq } from "drizzle-orm";
import { getDb } from "@/lib/db";
import { webhookEvents } from "@/lib/db/schema";
import { processLemonEvent } from "@/lib/billing/handle-event";
import { verifyLemonSignature } from "@/lib/billing/lemonsqueezy";
import { env } from "@/lib/env";
import { json } from "@/lib/http";
import { log } from "@/lib/logger";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

/**
 * POST /api/webhooks/lemonsqueezy
 * - 用原始 body 做 HMAC-SHA256 校验（必须先取 text 再 JSON.parse）
 * - 用 `provider:event_id` 做主键做幂等，重放不会重复加点数
 * - 无论业务是否可处理都返回 2xx（避免 Lemon Squeezy 无意义重试），异常记录到 webhook_events.error
 */
export async function POST(req: Request) {
  const secret = env().LEMONSQUEEZY_WEBHOOK_SECRET;
  if (!secret) {
    return json({ error: { code: "not_configured", message: "未配置 LEMONSQUEEZY_WEBHOOK_SECRET" } }, { status: 503 });
  }

  const raw = await req.text();
  const signature = req.headers.get("x-signature");
  if (!verifyLemonSignature(raw, signature, secret)) {
    log.warn("billing.webhook.bad_signature");
    return json({ error: { code: "unauthorized", message: "签名校验失败" } }, { status: 401 });
  }

  let payload: Record<string, unknown>;
  try {
    payload = JSON.parse(raw);
  } catch {
    return json({ error: { code: "bad_request", message: "payload 不是合法 JSON" } }, { status: 400 });
  }

  const meta = (payload.meta ?? {}) as { event_name?: string; webhook_id?: string };
  const eventName = meta.event_name ?? "unknown";
  const eventId = String(meta.webhook_id ?? (payload.data as { id?: string } | undefined)?.id ?? `${eventName}-${Date.now()}`);
  const key = `lemonsqueezy:${eventId}`;

  const db = await getDb();
  const inserted = await db
    .insert(webhookEvents)
    .values({ id: key, provider: "lemonsqueezy", type: eventName, payload })
    .onConflictDoNothing()
    .returning({ id: webhookEvents.id });

  if (inserted.length === 0) {
    return json({ ok: true, duplicate: true });
  }

  try {
    const result = await processLemonEvent(payload as Parameters<typeof processLemonEvent>[0]);
    await db
      .update(webhookEvents)
      .set({ processedAt: new Date(), error: result.note ?? null })
      .where(eq(webhookEvents.id, key));
    return json({ ok: true, ...result });
  } catch (err) {
    const message = err instanceof Error ? err.message : String(err);
    log.error("billing.webhook.failed", { event: eventName, error: message });
    await db.update(webhookEvents).set({ error: message.slice(0, 500) }).where(eq(webhookEvents.id, key));
    return json({ ok: false, error: message }, { status: 500 });
  }
}
