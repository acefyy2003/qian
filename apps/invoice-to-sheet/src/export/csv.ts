import type { ParsedDocument } from '../types';
import { SUMMARY_HEADERS, summaryRow } from './rows';

function escapeCell(value: string | number): string {
  const text = String(value);
  return /[",\r\n]/.test(text) ? `"${text.replace(/"/g, '""')}"` : text;
}

/** 生成带 BOM 的 UTF-8 CSV，Excel 直接双击打开不乱码。 */
export function recordsToCsv(records: ParsedDocument[]): string {
  const lines = [SUMMARY_HEADERS.map((header) => escapeCell(header)).join(',')];
  for (const record of records) {
    lines.push(summaryRow(record).map((cell) => escapeCell(cell)).join(','));
  }
  return `\uFEFF${lines.join('\r\n')}\r\n`;
}
