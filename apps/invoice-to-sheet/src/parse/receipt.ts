import type { ParsedDocument } from '../types';
import type { Row } from './layout';
import { compact, parseAmount, toIsoDate } from './normalize';

const PARTY_LABEL = /(?:付款单位|付款方|交款人|客户名称|单位名称|付款人|购买方|客户)/;
const PAYEE_LABEL = /(?:收款单位|收款方|收款人|销售方)/;

function cellValue(cell: { text: string }): string {
  return compact(cell.text).replace(/^[:：]+/, '').trim();
}

function collectParties(rows: Row[], label: RegExp): string[] {
  const values: string[] = [];
  for (const row of rows) {
    for (const cell of row.cells) {
      const text = compact(cell.text);
      const matched = text.match(new RegExp(`(?:${label.source})[:：](.+)`));
      if (!matched?.[1]) continue;
      const value = cellValue({ text: matched[1] }).split(
        /(?:金额|合计|日期|电话|备注|收款|付款|人民币)/,
      )[0];
      if (value && value.length >= 2 && value.length <= 50) values.push(value.trim());
    }
  }
  return values;
}

/** 解析通用收据（收据号 / 日期 / 付款方 / 金额）。 */
export function parseReceipt(
  rows: Row[],
  base: { fileName: string; pageCount: number; textLength: number },
): ParsedDocument {
  const warnings: string[] = [];
  let number: string | undefined;
  let date: string | undefined;

  for (const row of rows) {
    if (!number) {
      const matched = row.compact.match(/(?:收据号码|收据号|收据编号|编号|No\.?)[:：]?([A-Za-z0-9-]{3,24})/i);
      if (matched?.[1]) number = matched[1];
    }
    if (!date) {
      const matched = row.compact.match(/(\d{4})[年./-](\d{1,2})[月./-](\d{1,2})/);
      if (matched?.[1] && matched[2] && matched[3]) {
        date = toIsoDate(Number(matched[1]), Number(matched[2]), Number(matched[3]));
      }
    }
  }

  const payers = collectParties(rows, PARTY_LABEL);
  const payees = collectParties(rows, PAYEE_LABEL);

  let totalAmount: number | undefined;
  for (const row of rows) {
    if (!row.compact.startsWith('合计') && !row.compact.includes('合计金额')) continue;
    const matched = row.compact.match(/[¥￥]?(-?[\d,]+\.\d{2})/);
    if (matched?.[1]) {
      totalAmount = parseAmount(matched[1]);
      break;
    }
  }
  if (totalAmount === undefined) {
    for (const row of rows) {
      const matched = row.compact.match(/(?:金额|人民币|小写)[:：]?[¥￥]?(-?[\d,]+\.\d{2})/);
      if (matched?.[1]) {
        totalAmount = parseAmount(matched[1]);
        break;
      }
    }
  }
  if (totalAmount === undefined) {
    const all = rows
      .flatMap((row) => [...row.compact.matchAll(/[¥￥](-?[\d,]+\.\d{2})/g)])
      .map((matched) => parseAmount(matched[1]))
      .filter((value): value is number => value !== undefined);
    if (all.length > 0) totalAmount = Math.max(...all);
  }

  if (!number) warnings.push('未识别到收据编号');
  if (!date) warnings.push('未识别到日期');
  if (totalAmount === undefined) warnings.push('未识别到金额');
  if (payers.length === 0) warnings.push('未识别到付款方');

  const hits = [number, date, payers[0], totalAmount].filter(Boolean).length;

  return {
    fileName: base.fileName,
    kind: 'receipt',
    invoiceType: '收据',
    number,
    date,
    buyerName: payers[0],
    sellerName: payees[0],
    totalAmount,
    payee: payees[0],
    items: [],
    pageCount: base.pageCount,
    textLength: base.textLength,
    confidence: Math.round((hits / 4) * 100) / 100,
    warnings,
  };
}
