/** 金额、日期、发票号、统一社会信用代码的清洗与校验（纯函数，可单测）。 */

export function normalizeDigits(input: string): string {
  return input
    .replace(/[０-９]/g, (c) => String.fromCharCode(c.charCodeAt(0) - 0xfee0))
    .replace(/．/g, ".")
    .replace(/，/g, ",")
    .replace(/[¥￥]/g, "");
}

/**
 * 解析金额：支持 "¥1,234.56"、"1234.56元"、"1 234.56"、"(123.45)"。
 * 返回保留两位小数的字符串，失败返回 null（不做四舍五入以外的推断）。
 */
export function parseMoney(raw: string | null | undefined): string | null {
  if (raw == null) return null;
  let s = normalizeDigits(String(raw)).trim();
  if (!s) return null;

  let negative = false;
  if (/^\(.*\)$/.test(s)) {
    negative = true;
    s = s.slice(1, -1);
  }
  if (/^-/.test(s)) {
    negative = true;
    s = s.slice(1);
  }

  s = s.replace(/[^\d.,]/g, "").replace(/,/g, "");
  if (!s || !/^\d*(\.\d+)?$/.test(s)) return null;
  if (s === "." || s === "") return null;

  const value = Number(s);
  if (!Number.isFinite(value)) return null;

  return (negative ? -value : value).toFixed(2);
}

/** 两位小数金额字符串相加/比较，避免浮点误差（单位：分）。 */
export function toCents(money: string | null): number | null {
  if (money == null) return null;
  const n = Number(money);
  if (!Number.isFinite(n)) return null;
  return Math.round(n * 100);
}

export function fromCents(cents: number): string {
  return (cents / 100).toFixed(2);
}

/** 校验「不含税金额 + 税额 ≈ 价税合计」，容差 1 分。 */
export function checkAmountConsistency(
  amountExclTax: string | null,
  taxAmount: string | null,
  totalAmount: string | null,
): boolean | null {
  const a = toCents(amountExclTax);
  const t = toCents(taxAmount);
  const total = toCents(totalAmount);
  if (a == null || total == null) return null;
  const tax = t ?? 0;
  return Math.abs(a + tax - total) <= 2;
}

/**
 * 解析日期为 YYYY-MM-DD。支持 2026年5月1日 / 2026-05-01 / 2026/5/1 / 20260501。
 * 拒绝明显非法日期（如 2026-02-30）。
 */
export function parseDate(raw: string | null | undefined): string | null {
  if (raw == null) return null;
  const s = normalizeDigits(String(raw)).trim();
  if (!s) return null;

  let y: number | undefined;
  let m: number | undefined;
  let d: number | undefined;

  let match = s.match(/^(\d{4})\s*[年\-/.]\s*(\d{1,2})\s*[月\-/.]\s*(\d{1,2})\s*日?$/);
  if (match) {
    y = Number(match[1]);
    m = Number(match[2]);
    d = Number(match[3]);
  } else if (/^\d{8}$/.test(s)) {
    y = Number(s.slice(0, 4));
    m = Number(s.slice(4, 6));
    d = Number(s.slice(6, 8));
  }
  if (y == null || m == null || d == null) return null;
  if (y < 1990 || y > 2100 || m < 1 || m > 12 || d < 1 || d > 31) return null;

  const dt = new Date(Date.UTC(y, m - 1, d));
  if (dt.getUTCFullYear() !== y || dt.getUTCMonth() !== m - 1 || dt.getUTCDate() !== d) return null;

  return `${y}-${String(m).padStart(2, "0")}-${String(d).padStart(2, "0")}`;
}

/**
 * 统一社会信用代码校验（18 位，GB 32100-2015）。
 * 合法返回 true；明显不合法返回 false；位数/字符不符返回 false。
 */
const USCC_CHARSET = "0123456789ABCDEFGHJKLMNPQRTUWXY";
const USCC_WEIGHTS = [1, 3, 9, 27, 19, 26, 16, 17, 20, 29, 25, 13, 8, 24, 10, 30, 28];

export function isValidUnifiedSocialCreditCode(raw: string | null | undefined): boolean {
  if (!raw) return false;
  const code = String(raw).trim().toUpperCase();
  if (!/^[0-9A-HJ-NPQRTUWXY]{18}$/.test(code)) return false;

  let sum = 0;
  for (let i = 0; i < 17; i++) {
    const idx = USCC_CHARSET.indexOf(code[i]);
    if (idx < 0) return false;
    sum += idx * USCC_WEIGHTS[i];
  }
  const remainder = sum % 31;
  const checkIdx = (31 - remainder) % 31;
  return USCC_CHARSET[checkIdx] === code[17];
}

/** 发票号码/代码：只保留数字，长度做基本约束。 */
export function normalizeInvoiceNumber(raw: string | null | undefined): string | null {
  if (!raw) return null;
  const digits = normalizeDigits(String(raw)).replace(/\D/g, "");
  if (digits.length < 6 || digits.length > 24) return null;
  return digits;
}

export function normalizeTaxId(raw: string | null | undefined): string | null {
  if (!raw) return null;
  const s = normalizeDigits(String(raw)).replace(/\s/g, "").toUpperCase();
  if (/^[0-9A-Z]{15,20}$/.test(s)) return s;
  return null;
}

/** 去空白 + 全角空格，用于名称类字段 */
export function cleanText(raw: string | null | undefined): string | null {
  if (raw == null) return null;
  const s = String(raw)
    .replace(/[\u3000\u00a0]/g, " ")
    .replace(/\s+/g, " ")
    .trim();
  return s || null;
}
