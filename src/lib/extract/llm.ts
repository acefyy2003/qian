import { z } from "zod";
import { env } from "@/lib/env";
import { log } from "@/lib/logger";
import { parseDate, parseMoney } from "./fields";
import type { ExtractedInvoice } from "./normalize";

/**
 * 可选的 LLM 字段归一：仅在「规则结果置信度低且缺关键字段」时调用，
 * 目的是把成本压到几乎为 0（正常 95% 的票据走不到这里）。
 * 任何失败都不影响主流程，只记 warning。
 */
const LlmSchema = z.object({
  invoice_code: z.string().nullable().optional(),
  invoice_number: z.string().nullable().optional(),
  issue_date: z.string().nullable().optional(),
  seller_name: z.string().nullable().optional(),
  seller_tax_id: z.string().nullable().optional(),
  buyer_name: z.string().nullable().optional(),
  buyer_tax_id: z.string().nullable().optional(),
  amount_excl_tax: z.string().nullable().optional(),
  tax_amount: z.string().nullable().optional(),
  total_amount: z.string().nullable().optional(),
  currency: z.string().nullable().optional(),
});

export type LlmRefinement = z.infer<typeof LlmSchema>;

export async function refineWithLlm(
  invoice: ExtractedInvoice,
  ocrText?: string,
): Promise<{ invoice: ExtractedInvoice; used: boolean; costMicros: number }> {
  const e = env();
  const missingCritical = !invoice.invoice_number || !invoice.total_amount || !invoice.issue_date;
  if (!e.LLM_ENABLED || !e.LLM_API_KEY || !missingCritical || !ocrText || invoice.confidence >= 90) {
    return { invoice, used: false, costMicros: 0 };
  }

  const prompt = [
    "你是中国发票/收据结构化助手。下面是 OCR 识别出的文本与已解析字段，请补全缺失字段。",
    "只输出 JSON，不要解释。金额用两位小数字符串，日期用 YYYY-MM-DD，无法确定的字段给 null。",
    `已解析字段: ${JSON.stringify({
      invoice_code: invoice.invoice_code,
      invoice_number: invoice.invoice_number,
      issue_date: invoice.issue_date,
      total_amount: invoice.total_amount,
      seller_name: invoice.seller.name,
    })}`,
    `OCR 文本:\n${ocrText.slice(0, 4000)}`,
  ].join("\n");

  try {
    const res = await fetch(`${e.LLM_BASE_URL.replace(/\/$/, "")}/chat/completions`, {
      method: "POST",
      headers: { "Content-Type": "application/json", Authorization: `Bearer ${e.LLM_API_KEY}` },
      body: JSON.stringify({
        model: e.LLM_MODEL,
        temperature: 0,
        response_format: { type: "json_object" },
        messages: [{ role: "user", content: prompt }],
      }),
      signal: AbortSignal.timeout(8000),
    });
    if (!res.ok) throw new Error(`LLM HTTP ${res.status}`);
    const body = (await res.json()) as { choices?: Array<{ message?: { content?: string } }> };
    const content = body.choices?.[0]?.message?.content;
    if (!content) throw new Error("LLM 返回为空");

    const parsed = LlmSchema.parse(JSON.parse(content));
    const merged: ExtractedInvoice = {
      ...invoice,
      invoice_code: invoice.invoice_code ?? parsed.invoice_code ?? null,
      invoice_number: invoice.invoice_number ?? parsed.invoice_number ?? null,
      issue_date: invoice.issue_date ?? parseDate(parsed.issue_date ?? null),
      seller: {
        name: invoice.seller.name ?? parsed.seller_name ?? null,
        tax_id: invoice.seller.tax_id ?? parsed.seller_tax_id ?? null,
      },
      buyer: {
        name: invoice.buyer.name ?? parsed.buyer_name ?? null,
        tax_id: invoice.buyer.tax_id ?? parsed.buyer_tax_id ?? null,
      },
      amount_excl_tax: invoice.amount_excl_tax ?? parseMoney(parsed.amount_excl_tax ?? null),
      tax_amount: invoice.tax_amount ?? parseMoney(parsed.tax_amount ?? null),
      total_amount: invoice.total_amount ?? parseMoney(parsed.total_amount ?? null),
      currency: invoice.currency ?? parsed.currency ?? "CNY",
      warnings: [...invoice.warnings.filter((w) => w !== "missing_invoice_number"), "llm_refined"],
      confidence: Math.min(99, invoice.confidence + 15),
    };
    log.info("llm.refined", { model: e.LLM_MODEL });
    return { invoice: merged, used: true, costMicros: 3_000 };
  } catch (err) {
    log.warn("llm.refine_failed", { error: err instanceof Error ? err.message : String(err) });
    return {
      invoice: { ...invoice, warnings: [...invoice.warnings, "llm_refine_failed"] },
      used: false,
      costMicros: 0,
    };
  }
}
