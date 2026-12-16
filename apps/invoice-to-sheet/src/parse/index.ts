import type { ExtractedText, ParsedDocument } from '../types';
import { parseInvoice } from './invoice';
import { toRows } from './layout';
import { parseReceipt } from './receipt';

/**
 * 解析入口：先判断文档类型（发票 / 收据），再走对应规则。
 * 纯函数，不接触网络与存储。
 */
export function parseDocument(fileName: string, extracted: ExtractedText): ParsedDocument {
  const base = {
    fileName,
    pageCount: extracted.pageCount,
    textLength: extracted.textLength,
  };

  if (extracted.textLength < 20) {
    return {
      fileName,
      kind: 'unknown',
      items: [],
      pageCount: extracted.pageCount,
      textLength: extracted.textLength,
      confidence: 0,
      warnings: ['未提取到文本层：这可能是一张扫描件/图片型 PDF，需要 OCR（当前版本未接入）'],
    };
  }

  const rows = toRows(extracted.lines);
  const head = rows.slice(0, 40).map((row) => row.compact).join('|');
  const looksLikeInvoice = /发票/.test(head);
  const looksLikeReceipt = /收据/.test(head);

  if (looksLikeInvoice) return parseInvoice(rows, base);
  if (looksLikeReceipt) return parseReceipt(rows, base);

  return {
    fileName,
    kind: 'unknown',
    items: [],
    pageCount: extracted.pageCount,
    textLength: extracted.textLength,
    confidence: 0,
    warnings: ['未能判断文档类型（既不像发票也不像收据），请确认文件内容'],
  };
}
