/**
 * 环境变量读取与校验。
 * 设计原则：本地开发零配置可跑（不填任何变量 → PGlite + mock OCR + 本地文件存储）。
 */
import { z } from "zod";

const bool = (def: boolean) =>
  z
    .string()
    .optional()
    .transform((v) => (v == null || v === "" ? def : /^(1|true|yes|on)$/i.test(v)));

const EnvSchema = z.object({
  APP_URL: z.string().default("http://localhost:3000"),
  DATABASE_URL: z.string().optional(),
  PGLITE_DIR: z.string().default(".data/pglite"),

  OCR_PROVIDER: z.enum(["mock", "aliyun", "tencent"]).default("mock"),
  OCR_TIMEOUT_MS: z.coerce.number().int().positive().default(20_000),

  ALIYUN_ACCESS_KEY_ID: z.string().optional(),
  ALIYUN_ACCESS_KEY_SECRET: z.string().optional(),
  ALIYUN_OCR_ENDPOINT: z.string().default("ocr-api.cn-hangzhou.aliyuncs.com"),

  TENCENT_SECRET_ID: z.string().optional(),
  TENCENT_SECRET_KEY: z.string().optional(),
  TENCENT_REGION: z.string().default("ap-guangzhou"),

  LLM_ENABLED: bool(false),
  LLM_BASE_URL: z.string().default("https://api.deepseek.com/v1"),
  LLM_API_KEY: z.string().optional(),
  LLM_MODEL: z.string().default("deepseek-chat"),

  R2_ACCOUNT_ID: z.string().optional(),
  R2_ACCESS_KEY_ID: z.string().optional(),
  R2_SECRET_ACCESS_KEY: z.string().optional(),
  R2_BUCKET: z.string().default("qian-invoices"),
  /** 提取成功后是否保留原件；默认 false（处理完即删，最小化数据留存） */
  KEEP_ORIGINAL: bool(false),

  LEMONSQUEEZY_WEBHOOK_SECRET: z.string().optional(),
  LEMONSQUEEZY_API_KEY: z.string().optional(),
  LEMONSQUEEZY_STORE_ID: z.string().optional(),

  /** 全站每日 OCR 预算（元），超限后拒绝新任务，用于硬性控制现金成本 */
  DAILY_OCR_BUDGET_YUAN: z.coerce.number().nonnegative().default(15),
  /** 匿名体验页每个 IP 每日次数 */
  DEMO_IP_DAILY_LIMIT: z.coerce.number().int().nonnegative().default(3),

  ADMIN_TOKEN: z.string().optional(),
});

export type Env = z.infer<typeof EnvSchema>;

let cached: Env | null = null;

export function env(): Env {
  if (cached) return cached;
  const parsed = EnvSchema.safeParse(process.env);
  if (!parsed.success) {
    const detail = parsed.error.issues
      .map((i) => `${i.path.join(".")}: ${i.message}`)
      .join("; ");
    throw new Error(`环境变量配置错误: ${detail}`);
  }
  cached = parsed.data;
  return cached;
}

/** 是否使用本地嵌入式 Postgres（PGlite） */
export function isEmbeddedDb(): boolean {
  return !env().DATABASE_URL || env().DATABASE_URL === "";
}
