import { eq } from "drizzle-orm";
import type { Db } from "@/lib/db";
import { usageLedger, users } from "@/lib/db/schema";
import { planOf } from "@/lib/billing/plans";
import { cstMonthKey } from "@/lib/time";
import { ApiError } from "@/lib/http";

type Tx = Parameters<Parameters<Db["transaction"]>[0]>[0];

export interface CreditState {
  planCredits: number;
  packCredits: number;
  total: number;
}

export type Bucket = "plan" | "pack";

async function lockUser(tx: Tx, userId: string) {
  const rows = await tx.select().from(users).where(eq(users.id, userId)).for("update").limit(1);
  const u = rows[0];
  if (!u) throw new ApiError("forbidden", "用户不存在或已被删除");
  return u;
}

/**
 * 套餐额度按自然月重置（Asia/Shanghai）。购买的 pack 点数不结转、不清零。
 * 幂等：同一自然月内多次调用只发一次。
 */
async function ensureMonthlyGrant(tx: Tx, user: typeof users.$inferSelect) {
  const period = cstMonthKey();
  if (user.lastGrantAt && cstMonthKey(user.lastGrantAt) === period) return user;

  const allowance = planOf(user.plan).monthlyCredits;
  const delta = allowance - user.planCredits;
  const balanceAfter = allowance + user.packCredits;

  const [updated] = await tx
    .update(users)
    .set({ planCredits: allowance, lastGrantAt: new Date(), updatedAt: new Date() })
    .where(eq(users.id, user.id))
    .returning();

  await tx.insert(usageLedger).values({
    userId: user.id,
    delta,
    balanceAfter,
    reason: "monthly_grant",
    meta: { period, plan: user.plan, allowance },
  });

  return updated;
}

export async function getBalance(db: Db, userId: string): Promise<CreditState> {
  const u = await db.transaction(async (tx) => {
    const locked = await lockUser(tx, userId);
    return ensureMonthlyGrant(tx, locked);
  });
  return { planCredits: u.planCredits, packCredits: u.packCredits, total: u.planCredits + u.packCredits };
}

/**
 * 扣点数。先扣套餐额度，再扣点数包。整段在事务里做，行锁保证并发安全。
 */
export async function chargeCredits(
  db: Db,
  userId: string,
  opts: { amount?: number; jobId?: string; reason?: string },
): Promise<{ bucket: Bucket; state: CreditState }> {
  const amount = opts.amount ?? 1;

  return db.transaction(async (tx) => {
    const locked = await ensureMonthlyGrant(tx, await lockUser(tx, userId));
    const available = locked.planCredits + locked.packCredits;
    if (available < amount) {
      throw new ApiError(
        "insufficient_credits",
        `可用点数不足（需要 ${amount}，剩余 ${available}）。请升级 Pro 或购买点数包。`,
        { required: amount, available },
      );
    }

    const fromPlan = Math.min(locked.planCredits, amount);
    const fromPack = amount - fromPlan;
    const planCredits = locked.planCredits - fromPlan;
    const packCredits = locked.packCredits - fromPack;

    await tx
      .update(users)
      .set({ planCredits, packCredits, updatedAt: new Date() })
      .where(eq(users.id, userId));

    await tx.insert(usageLedger).values({
      userId,
      jobId: opts.jobId,
      delta: -amount,
      balanceAfter: planCredits + packCredits,
      reason: opts.reason ?? "extraction",
      meta: { fromPlan, fromPack },
    });

    return {
      bucket: fromPlan > 0 ? ("plan" as const) : ("pack" as const),
      state: { planCredits, packCredits, total: planCredits + packCredits },
    };
  });
}

/** 任务失败时原路退回（回到扣费时的那个桶）。 */
export async function refundCredits(
  db: Db,
  userId: string,
  opts: { amount?: number; jobId?: string; bucket?: Bucket },
): Promise<void> {
  const amount = opts.amount ?? 1;
  await db.transaction(async (tx) => {
    const locked = await lockUser(tx, userId);
    const planCredits = locked.planCredits + (opts.bucket === "pack" ? 0 : amount);
    const packCredits = locked.packCredits + (opts.bucket === "pack" ? amount : 0);

    await tx
      .update(users)
      .set({ planCredits, packCredits, updatedAt: new Date() })
      .where(eq(users.id, userId));

    await tx.insert(usageLedger).values({
      userId,
      jobId: opts.jobId,
      delta: amount,
      balanceAfter: planCredits + packCredits,
      reason: "refund",
      meta: { bucket: opts.bucket ?? "plan" },
    });
  });
}

/** 购买点数包 / 订阅续期发放（由支付 webhook 调用）。 */
export async function grantCredits(
  db: Db,
  userId: string,
  opts: { amount: number; reason: "order_pack" | "monthly_grant" | "admin_adjust"; meta?: unknown },
): Promise<CreditState> {
  return db.transaction(async (tx) => {
    const locked = await lockUser(tx, userId);
    const packCredits = locked.packCredits + opts.amount;
    await tx
      .update(users)
      .set({ packCredits, updatedAt: new Date() })
      .where(eq(users.id, userId));
    await tx.insert(usageLedger).values({
      userId,
      delta: opts.amount,
      balanceAfter: locked.planCredits + packCredits,
      reason: opts.reason,
      meta: opts.meta as Record<string, unknown> | undefined,
    });
    return { planCredits: locked.planCredits, packCredits, total: locked.planCredits + packCredits };
  });
}
