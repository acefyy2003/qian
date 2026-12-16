/**
 * 套餐与点数包定义。价格与额度的取舍见 docs/billing-cost.md：
 * 单页综合成本约 ¥0.055（OCR ¥0.05 + LLM ¥0.005），因此：
 * - Free 10 页/月：获客成本 ≈ ¥0.55/人
 * - Pro ¥59/月 600 页：毛利 ≈ ¥59 - ¥33 - 支付手续费(≈¥3.5) ≈ ¥22
 * - 点数包 500 页 ¥69（≈¥0.138/页）、2000 页 ¥249（≈¥0.125/页）
 */
export type PlanKey = "free" | "pro";

export interface Plan {
  key: PlanKey;
  name: string;
  /** 每月套餐内点数（1 点 = 1 页文档） */
  monthlyCredits: number;
  /** 每分钟请求数上限 */
  ratePerMinute: number;
  /** 单文件大小上限（MB） */
  maxFileMb: number;
  /** 结果可查询天数 */
  historyDays: number;
  priceCny: number;
}

export const PLANS: Record<PlanKey, Plan> = {
  free: {
    key: "free",
    name: "Free",
    monthlyCredits: 10,
    ratePerMinute: 3,
    maxFileMb: 5,
    historyDays: 1,
    priceCny: 0,
  },
  pro: {
    key: "pro",
    name: "Pro",
    monthlyCredits: 600,
    ratePerMinute: 60,
    maxFileMb: 10,
    historyDays: 30,
    priceCny: 59,
  },
};

export function planOf(plan: string | null | undefined): Plan {
  return plan === "pro" ? PLANS.pro : PLANS.free;
}

export interface CreditPack {
  key: string;
  credits: number;
  priceCny: number;
  label: string;
}

export const CREDIT_PACKS: Record<string, CreditPack> = {
  pack_500: { key: "pack_500", credits: 500, priceCny: 69, label: "500 页点数包" },
  pack_2000: { key: "pack_2000", credits: 2000, priceCny: 249, label: "2000 页点数包" },
};

export const GLOBAL_LIMITS = {
  /** 单文件绝对上限，防内存打爆 */
  maxFileMb: 10,
  /** 单任务可处理页数（PDF 多页） */
  maxPagesPerJob: 20,
  /** 单页成本，单位 1e-6 元（用于预算保护） */
  costPerPageMicros: 55_000,
};
