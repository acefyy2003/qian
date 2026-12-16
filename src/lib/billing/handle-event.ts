import { eq } from "drizzle-orm";
import { getDb } from "@/lib/db";
import { subscriptions, users } from "@/lib/db/schema";
import { CREDIT_PACKS, PLANS } from "@/lib/billing/plans";
import { grantCredits } from "@/lib/quota/credits";
import { log } from "@/lib/logger";

interface LemonWebhookPayload {
  meta?: {
    event_name?: string;
    custom_data?: Record<string, string>;
    test_mode?: boolean;
  };
  data?: {
    id?: string;
    type?: string;
    attributes?: Record<string, unknown>;
  };
}

async function resolveUserId(
  db: Awaited<ReturnType<typeof getDb>>,
  payload: LemonWebhookPayload,
): Promise<string | null> {
  const customId = payload.meta?.custom_data?.user_id;
  if (customId) return customId;

  const email = payload.data?.attributes?.user_email;
  if (typeof email === "string" && email) {
    const rows = await db.select({ id: users.id }).from(users).where(eq(users.email, email.toLowerCase())).limit(1);
    return rows[0]?.id ?? null;
  }
  return null;
}

/**
 * 处理已通过签名校验的支付事件。
 * 约定：结账链接里带 custom_data = { user_id, pack_key? , plan? }，这是最可靠的关联方式。
 */
export async function processLemonEvent(payload: LemonWebhookPayload): Promise<{ handled: string; note?: string }> {
  const db = await getDb();
  const eventName = payload.meta?.event_name ?? "unknown";
  const userId = await resolveUserId(db, payload);

  if (!userId) {
    log.warn("billing.user_unresolved", { event: eventName });
    return { handled: "skipped", note: "无法关联到用户（缺少 custom_data.user_id 且 email 未匹配）" };
  }

  if (eventName.startsWith("order_")) {
    const packKey = payload.meta?.custom_data?.pack_key;
    const pack = packKey ? CREDIT_PACKS[packKey] : undefined;
    const status = String(payload.data?.attributes?.status ?? "");

    if (!pack) return { handled: "skipped", note: `未知 pack_key: ${packKey ?? "(空)"}` };
    if (status && status !== "paid") return { handled: "skipped", note: `订单状态 ${status}` };

    const state = await grantCredits(db, userId, {
      amount: pack.credits,
      reason: "order_pack",
      meta: { order_id: payload.data?.id, pack_key: pack.key, event: eventName },
    });
    log.info("billing.pack_granted", { userId, credits: pack.credits, balance: state.total });
    return { handled: "pack_granted" };
  }

  if (eventName.startsWith("subscription_")) {
    const status = String(payload.data?.attributes?.status ?? "active");
    const subscriptionId = String(payload.data?.id ?? "");
    const plan = status === "active" || status === "on_trial" ? "pro" : "free";

    if (subscriptionId) {
      const endsAt = payload.data?.attributes?.ends_at;
      const renewsAt = payload.data?.attributes?.renews_at;
      await db
        .insert(subscriptions)
        .values({
          userId,
          lemonSubscriptionId: subscriptionId,
          plan: "pro",
          status,
          renewsAt: renewsAt ? new Date(String(renewsAt)) : null,
          endsAt: endsAt ? new Date(String(endsAt)) : null,
        })
        .onConflictDoUpdate({
          target: subscriptions.lemonSubscriptionId,
          set: {
            status,
            renewsAt: renewsAt ? new Date(String(renewsAt)) : null,
            endsAt: endsAt ? new Date(String(endsAt)) : null,
            updatedAt: new Date(),
          },
        });
    }

    // 升级到 Pro：立即发放本月额度（月度重置逻辑会按新套餐额度重算）
    if (plan === "pro") {
      await db
        .update(users)
        .set({
          plan: "pro",
          planCredits: PLANS.pro.monthlyCredits,
          lastGrantAt: new Date(),
          updatedAt: new Date(),
        })
        .where(eq(users.id, userId));
    } else {
      await db.update(users).set({ plan: "free", updatedAt: new Date() }).where(eq(users.id, userId));
    }

    log.info("billing.subscription_updated", { userId, status, plan });
    return { handled: "subscription_updated" };
  }

  return { handled: "ignored", note: eventName };
}
