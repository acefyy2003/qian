import {
  boolean,
  index,
  integer,
  jsonb,
  pgTable,
  primaryKey,
  text,
  timestamp,
  uniqueIndex,
  uuid,
} from "drizzle-orm/pg-core";

/**
 * 数据模型概览（详见 docs/architecture.md）：
 * users            用户与当前套餐/可用点数
 * apiKeys          API Key（只存哈希 + 前缀，明文仅创建时返回一次）
 * extractionJobs   提取任务（同时作为审计与成本核算的原始记录）
 * usageLedger      点数流水（充值/扣减/退款/月度赠送，append-only）
 * orders           Lemon Squeezy 订单（点数码）
 * subscriptions    Lemon Squeezy 订阅（Free/Pro）
 * webhookEvents    支付回调幂等记录
 * rateLimits       固定窗口限流计数器（用 DB 代替 Redis，省一档基础设施）
 * anonUsage        匿名体验页按 IP 的每日用量
 */

export const users = pgTable(
  "users",
  {
    id: uuid("id").primaryKey().defaultRandom(),
    email: text("email").notNull(),
    plan: text("plan").notNull().default("free"), // free | pro
    /** 套餐内点数：每月重置为套餐额度，不结转 */
    planCredits: integer("plan_credits").notNull().default(0),
    /** 购买的 API 点数包：不清零、优先扣套餐额度 */
    packCredits: integer("pack_credits").notNull().default(0),
    lemonCustomerId: text("lemon_customer_id"),
    lemonSubscriptionId: text("lemon_subscription_id"),
    /** 最近一次发放月度免费额度的时间，用于「每月只发一次」 */
    lastGrantAt: timestamp("last_grant_at", { withTimezone: true }),
    createdAt: timestamp("created_at", { withTimezone: true }).notNull().defaultNow(),
    updatedAt: timestamp("updated_at", { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [uniqueIndex("users_email_uq").on(t.email)],
);

export const apiKeys = pgTable(
  "api_keys",
  {
    id: uuid("id").primaryKey().defaultRandom(),
    userId: uuid("user_id")
      .notNull()
      .references(() => users.id, { onDelete: "cascade" }),
    name: text("name").notNull().default("default"),
    /** 明文前缀，用于 O(1) 定位记录，泄露也无法反推完整 Key */
    prefix: text("prefix").notNull(),
    hash: text("hash").notNull(),
    lastUsedAt: timestamp("last_used_at", { withTimezone: true }),
    revokedAt: timestamp("revoked_at", { withTimezone: true }),
    createdAt: timestamp("created_at", { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [
    uniqueIndex("api_keys_prefix_uq").on(t.prefix),
    uniqueIndex("api_keys_hash_uq").on(t.hash),
  ],
);

export const extractionJobs = pgTable(
  "extraction_jobs",
  {
    id: text("id").primaryKey(), // ext_<24hex>
    userId: uuid("user_id").references(() => users.id, { onDelete: "set null" }),
    apiKeyId: uuid("api_key_id").references(() => apiKeys.id, { onDelete: "set null" }),
    /** api | demo */
    channel: text("channel").notNull().default("api"),
    sourceType: text("source_type").notNull().default("upload"), // upload | url
    mimeType: text("mime_type").notNull(),
    sizeBytes: integer("size_bytes").notNull().default(0),
    storageKey: text("storage_key"),
    status: text("status").notNull().default("queued"), // queued | processing | succeeded | failed
    provider: text("provider"),
    docType: text("doc_type"),
    confidence: integer("confidence"), // 0-100
    result: jsonb("result"),
    warnings: jsonb("warnings"),
    errorCode: text("error_code"),
    errorMessage: text("error_message"),
    creditsCharged: integer("credits_charged").notNull().default(0),
    latencyMs: integer("latency_ms"),
    /** 供应商成本，单位：1e-6 元，便于精确汇总 */
    costMicros: integer("cost_micros").notNull().default(0),
    originalDeletedAt: timestamp("original_deleted_at", { withTimezone: true }),
    createdAt: timestamp("created_at", { withTimezone: true }).notNull().defaultNow(),
    finishedAt: timestamp("finished_at", { withTimezone: true }),
  },
  (t) => [
    index("jobs_user_created_idx").on(t.userId, t.createdAt),
    index("jobs_status_created_idx").on(t.status, t.createdAt),
  ],
);

export const usageLedger = pgTable(
  "usage_ledger",
  {
    id: uuid("id").primaryKey().defaultRandom(),
    userId: uuid("user_id")
      .notNull()
      .references(() => users.id, { onDelete: "cascade" }),
    jobId: text("job_id"),
    delta: integer("delta").notNull(), // 正数=入账，负数=扣减
    balanceAfter: integer("balance_after").notNull(),
    // monthly_grant | extraction | refund | order_pack | admin_adjust
    reason: text("reason").notNull(),
    meta: jsonb("meta"),
    createdAt: timestamp("created_at", { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [index("ledger_user_created_idx").on(t.userId, t.createdAt)],
);

export const orders = pgTable(
  "orders",
  {
    id: uuid("id").primaryKey().defaultRandom(),
    userId: uuid("user_id").references(() => users.id, { onDelete: "set null" }),
    lemonOrderId: text("lemon_order_id").notNull(),
    variantId: text("variant_id"),
    packKey: text("pack_key"),
    credits: integer("credits").notNull().default(0),
    amountCents: integer("amount_cents").notNull().default(0),
    currency: text("currency").notNull().default("CNY"),
    status: text("status").notNull().default("pending"), // pending | paid | refunded | failed
    payload: jsonb("payload"),
    createdAt: timestamp("created_at", { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [uniqueIndex("orders_lemon_order_uq").on(t.lemonOrderId)],
);

export const subscriptions = pgTable(
  "subscriptions",
  {
    id: uuid("id").primaryKey().defaultRandom(),
    userId: uuid("user_id")
      .notNull()
      .references(() => users.id, { onDelete: "cascade" }),
    lemonSubscriptionId: text("lemon_subscription_id").notNull(),
    variantId: text("variant_id"),
    plan: text("plan").notNull().default("pro"),
    // on_trial | active | paused | cancelled | expired
    status: text("status").notNull().default("active"),
    renewsAt: timestamp("renews_at", { withTimezone: true }),
    endsAt: timestamp("ends_at", { withTimezone: true }),
    createdAt: timestamp("created_at", { withTimezone: true }).notNull().defaultNow(),
    updatedAt: timestamp("updated_at", { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [uniqueIndex("subscriptions_lemon_uq").on(t.lemonSubscriptionId)],
);

export const webhookEvents = pgTable("webhook_events", {
  id: text("id").primaryKey(), // `${provider}:${eventId}`
  provider: text("provider").notNull(),
  type: text("type").notNull(),
  payload: jsonb("payload"),
  receivedAt: timestamp("received_at", { withTimezone: true }).notNull().defaultNow(),
  processedAt: timestamp("processed_at", { withTimezone: true }),
  error: text("error"),
});

export const rateLimits = pgTable("rate_limits", {
  key: text("key").primaryKey(),
  windowStart: timestamp("window_start", { withTimezone: true }).notNull(),
  count: integer("count").notNull().default(0),
});

export const anonUsage = pgTable(
  "anon_usage",
  {
    ipHash: text("ip_hash").notNull(),
    day: text("day").notNull(), // YYYY-MM-DD (Asia/Shanghai)
    count: integer("count").notNull().default(0),
    updatedAt: timestamp("updated_at", { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [primaryKey({ columns: [t.ipHash, t.day] })],
);

/** 系统级预算/开关，避免改配置就要重新部署 */
export const systemFlags = pgTable("system_flags", {
  key: text("key").primaryKey(),
  value: jsonb("value").notNull(),
  updatedAt: timestamp("updated_at", { withTimezone: true }).notNull().defaultNow(),
});

export type User = typeof users.$inferSelect;
export type ApiKey = typeof apiKeys.$inferSelect;
export type ExtractionJob = typeof extractionJobs.$inferSelect;
