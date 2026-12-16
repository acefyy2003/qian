import {
  checkAmountConsistency,
  cleanText,
  isValidUnifiedSocialCreditCode,
  normalizeInvoiceNumber,
  normalizeTaxId,
  parseDate,
  parseMoney,
} from "./fields";
import type { DocType, OcrItem, OcrRawResult } from "@/lib/ocr/types";

export interface ExtractedItem {
  name: string | null;
  spec: string | null;
  unit: string | null;
  quantity: string | null;
  unit_price: string | null;
  amount: string | null;
  tax_rate: string | null;
}

export interface ExtractedInvoice {
  doc_type: DocType;
  invoice_type: string | null;
  invoice_code: string | null;
  invoice_number: string | null;
  issue_date: string | null;
  seller: { name: string | null; tax_id: string | null };
  buyer: { name: string | null; tax_id: string | null };
  currency: string;
  amount_excl_tax: string | null;
  tax_amount: string | null;
  total_amount: string | null;
  items: ExtractedItem[];
  warnings: string[];
  confidence: number;
}

function normalizeItem(item: OcrItem): ExtractedItem {
  return {
    name: cleanText(item.name),
    spec: cleanText(item.spec),
    unit: cleanText(item.unit),
    quantity: item.quantity != null ? String(item.quantity).trim() || null : null,
    unit_price: parseMoney(item.unit_price),
    amount: parseMoney(item.amount),
    tax_rate: item.tax_rate ? cleanText(item.tax_rate) : null,
  };
}

/**
 * 把供应商原始结果归一成稳定 DTO，并做一致性校验。
 * 规则优先（成本≈0、可预测），低置信度时才交给 LLM 兜底（见 llm.ts）。
 */
export function normalizeInvoice(raw: OcrRawResult): ExtractedInvoice {
  const f = raw.fields;
  const warnings: string[] = [];
  let confidence = Math.max(0, Math.min(100, Math.round(raw.confidence || 0)));

  const sellerTaxId = normalizeTaxId(f.seller_tax_id);
  const buyerTaxId = normalizeTaxId(f.buyer_tax_id);
  const invoiceNumber = normalizeInvoiceNumber(f.invoice_number);
  const invoiceCode = normalizeInvoiceNumber(f.invoice_code);
  const issueDate = parseDate(f.issue_date);
  const amountExclTax = parseMoney(f.amount_excl_tax);
  const taxAmount = parseMoney(f.tax_amount);
  const totalAmount = parseMoney(f.total_amount);

  if (!invoiceNumber) {
    warnings.push("missing_invoice_number");
    confidence -= 10;
  }
  if (!issueDate) {
    warnings.push("missing_or_invalid_issue_date");
    confidence -= 10;
  }
  if (totalAmount == null) {
    warnings.push("missing_total_amount");
    confidence -= 20;
  }
  if (!cleanText(f.seller_name)) {
    warnings.push("missing_seller_name");
    confidence -= 10;
  }

  // 信用代码只有明显不合法（校验位错误）才告警；缺失不扣分（部分收据本来没有）
  if (sellerTaxId && !isValidUnifiedSocialCreditCode(sellerTaxId)) {
    warnings.push("seller_tax_id_checksum_failed");
    confidence -= 5;
  }
  if (buyerTaxId && !isValidUnifiedSocialCreditCode(buyerTaxId)) {
    warnings.push("buyer_tax_id_checksum_failed");
    confidence -= 3;
  }

  const consistent = checkAmountConsistency(amountExclTax, taxAmount, totalAmount);
  if (consistent === false) {
    warnings.push("amount_mismatch");
    confidence -= 15;
  }

  return {
    doc_type: raw.docType,
    invoice_type: cleanText(f.invoice_type),
    invoice_code: invoiceCode,
    invoice_number: invoiceNumber,
    issue_date: issueDate,
    seller: { name: cleanText(f.seller_name), tax_id: sellerTaxId },
    buyer: { name: cleanText(f.buyer_name), tax_id: buyerTaxId },
    currency: cleanText(f.currency)?.toUpperCase() ?? "CNY",
    amount_excl_tax: amountExclTax,
    tax_amount: taxAmount,
    total_amount: totalAmount,
    items: raw.items.map(normalizeItem).filter((i) => i.name || i.amount),
    warnings,
    confidence: Math.max(0, Math.min(100, confidence)),
  };
}
