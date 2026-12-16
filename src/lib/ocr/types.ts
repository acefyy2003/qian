/** OCR 供应商适配层的公共契约：上层只认这套中性字段，换供应商不影响业务代码。 */

export type DocType = "vat_invoice" | "receipt" | "travel_ticket" | "unknown";

export interface OcrInput {
  bytes: Uint8Array;
  mime: string;
  fileName?: string;
}

/** 中立字段名（与供应商原生字段解耦），归一化层按这套 key 读取。 */
export type CanonicalFieldKey =
  | "invoice_type"
  | "invoice_code"
  | "invoice_number"
  | "issue_date"
  | "seller_name"
  | "seller_tax_id"
  | "buyer_name"
  | "buyer_tax_id"
  | "amount_excl_tax"
  | "tax_amount"
  | "total_amount"
  | "currency";

export interface OcrItem {
  name?: string;
  spec?: string;
  unit?: string;
  quantity?: string;
  unit_price?: string;
  amount?: string;
  tax_rate?: string;
}

export interface OcrRawResult {
  provider: string;
  docType: DocType;
  fields: Partial<Record<CanonicalFieldKey, string>>;
  items: OcrItem[];
  text?: string;
  /** 0-100，供应商自评置信度 */
  confidence: number;
  /** 本次调用成本，单位 1e-6 元 */
  costMicros: number;
  raw?: unknown;
}

export interface OcrProvider {
  readonly name: string;
  recognize(input: OcrInput): Promise<OcrRawResult>;
}

export class OcrError extends Error {
  provider: string;
  code: string;

  constructor(provider: string, code: string, message: string, cause?: unknown) {
    super(message, { cause });
    this.provider = provider;
    this.code = code;
    this.name = "OcrError";
  }
}

/** 从供应商返回的嵌套对象中按多个候选 key 取值（大小写不敏感）。 */
export function pick(obj: unknown, keys: string[]): string | undefined {
  if (!obj || typeof obj !== "object") return undefined;
  const record = obj as Record<string, unknown>;
  const lowered = new Map(Object.keys(record).map((k) => [k.toLowerCase(), k]));
  for (const key of keys) {
    const actual = lowered.get(key.toLowerCase());
    if (actual == null) continue;
    const v = record[actual];
    if (v == null) continue;
    if (typeof v === "string" && v.trim()) return v.trim();
    if (typeof v === "number") return String(v);
  }
  return undefined;
}

/** 在任意嵌套 JSON 中找到第一个「像发票」的对象，用于兼容不同版本返回结构。 */
export function findInvoiceNode(
  node: unknown,
  depth = 0,
  markers = ["invoicenumber", "invoicecode", "invoice_no", "invoiceamount", "total"],
): Record<string, unknown> | null {
  if (!node || typeof node !== "object" || depth > 6) return null;
  const record = node as Record<string, unknown>;
  const keys = Object.keys(record).map((k) => k.toLowerCase());
  if (keys.some((k) => markers.includes(k))) return record;
  for (const value of Object.values(record)) {
    const found = findInvoiceNode(value, depth + 1, markers);
    if (found) return found;
  }
  return null;
}
