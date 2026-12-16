import { fromCents, toCents } from "./fields";
import type { ExtractedInvoice } from "./normalize";

/**
 * 导出用扁平行：Excel / CSV 列固定，方便用户直接财务入账。
 * 金额统一输出两位小数字符串，避免 Excel 浮点误差。
 */
export interface ExportRow {
  发票类型: string;
  发票代码: string;
  发票号码: string;
  开票日期: string;
  销售方名称: string;
  销售方税号: string;
  购买方名称: string;
  购买方税号: string;
  不含税金额: string;
  税额: string;
  价税合计: string;
  币种: string;
  商品明细: string;
  置信度: string;
  告警: string;
}

export const EXPORT_COLUMNS: Array<keyof ExportRow> = [
  "发票类型",
  "发票代码",
  "发票号码",
  "开票日期",
  "销售方名称",
  "销售方税号",
  "购买方名称",
  "购买方税号",
  "不含税金额",
  "税额",
  "价税合计",
  "币种",
  "商品明细",
  "置信度",
  "告警",
];

export function toExportRow(invoice: ExtractedInvoice): ExportRow {
  return {
    发票类型: invoice.invoice_type ?? "",
    发票代码: invoice.invoice_code ?? "",
    发票号码: invoice.invoice_number ?? "",
    开票日期: invoice.issue_date ?? "",
    销售方名称: invoice.seller.name ?? "",
    销售方税号: invoice.seller.tax_id ?? "",
    购买方名称: invoice.buyer.name ?? "",
    购买方税号: invoice.buyer.tax_id ?? "",
    不含税金额: invoice.amount_excl_tax ?? "",
    税额: invoice.tax_amount ?? "",
    价税合计: invoice.total_amount ?? "",
    币种: invoice.currency,
    商品明细: invoice.items
      .map((i) => [i.name, i.amount].filter(Boolean).join(" / "))
      .filter(Boolean)
      .join("; "),
    置信度: String(invoice.confidence),
    告警: invoice.warnings.join(","),
  };
}

/** 生成 CSV（带 BOM，Excel 打开中文不乱码） */
export function toCsv(invoices: ExtractedInvoice[]): string {
  const rows = invoices.map(toExportRow);
  const escape = (v: string) => (/[",\n]/.test(v) ? `"${v.replace(/"/g, '""')}"` : v);
  const header = EXPORT_COLUMNS.join(",");
  const body = rows.map((r) => EXPORT_COLUMNS.map((c) => escape(String(r[c] ?? ""))).join(","));
  return `\uFEFF${[header, ...body].join("\r\n")}`;
}

/** 汇总金额，用于页面上展示「本次合计」 */
export function sumTotals(invoices: ExtractedInvoice[]): string {
  const cents = invoices.reduce((acc, inv) => acc + (toCents(inv.total_amount) ?? 0), 0);
  return fromCents(cents);
}
