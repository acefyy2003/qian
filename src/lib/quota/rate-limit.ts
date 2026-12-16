import { sql } from "drizzle-orm";
import type { Db } from "@/lib/db";
import { queryRows } from "@/lib/db/raw";
import { cstDayKey, cstDayStart } from "@/lib/time";
import { env } from "@/lib/env";
import { ApiError } from "@/lib/http";

/**
 * 固定窗口限流，计数落在 Postgres。
 * 取舍：单机/低流量下比引入 Redis 省 ¥0-150/月，且天然多实例共享；
 * 代价是窗口边界有 2x 突发，对当前业务足够。
 */
export interface RateLimitResult {
  allowed: boolean;
  limit: number;
  used: number;
  resetAt: Date;
}

function minuteWindow(now = Date.now()): Date {
  return new Date(Math.floor(now / 60_000) * 60_000);
}

export async function checkRateLimit(
  db: Db,
  key: string,
  limitPerMinute: number,
): Promise<RateLimitResult> {
  const windowStart = minuteWindow();
  const iso = windowStart.toISOString();
  const rows = await queryRows<{ count: number }>(
    db,
    sql`
      insert into rate_limits (key, window_start, count)
      values (${key}, ${iso}::timestamptz, 1)
      on conflict (key) do update set
        count = case when rate_limits.window_start = ${iso}::timestamptz then rate_limits.count + 1 else 1 end,
        window_start = ${iso}::timestamptz
      returning count
    `,
  );
  const used = Number(rows[0]?.count ?? 1);
  return {
    allowed: used <= limitPerMinute,
    limit: limitPerMinute,
    used,
    resetAt: new Date(windowStart.getTime() + 60_000),
  };
}

/** 匿名体验页：按 IP 哈希 + 自然日计数。 */
export async function consumeAnonQuota(
  db: Db,
  ipHash: string,
): Promise<{ allowed: boolean; limit: number; used: number }> {
  const limit = env().DEMO_IP_DAILY_LIMIT;
  const rows = await queryRows<{ count: number }>(
    db,
    sql`
      insert into anon_usage (ip_hash, day, count)
      values (${ipHash}, ${cstDayKey()}, 1)
      on conflict (ip_hash, day) do update set count = anon_usage.count + 1, updated_at = now()
      returning count
    `,
  );
  const used = Number(rows[0]?.count ?? 1);
  return { allowed: used <= limit, limit, used };
}

/** 全站当日 OCR 花费是否已超预算（硬性现金上限）。 */
export async function dailySpendMicros(db: Db): Promise<number> {
  const rows = await queryRows<{ spend: string | null }>(
    db,
    sql`select coalesce(sum(cost_micros), 0)::text as spend from extraction_jobs where created_at >= ${cstDayStart().toISOString()}::timestamptz`,
  );
  return Number(rows[0]?.spend ?? 0);
}

export async function assertDailyBudget(db: Db): Promise<void> {
  const spent = await dailySpendMicros(db);
  const budget = env().DAILY_OCR_BUDGET_YUAN * 1_000_000;
  if (spent >= budget) {
    throw new ApiError(
      "budget_exceeded",
      `服务今日免费/低额额度已用尽，请稍后再试或升级 Pro。`,
      { spent_yuan: +(spent / 1e6).toFixed(4), budget_yuan: +(budget / 1e6).toFixed(2) },
    );
  }
}
