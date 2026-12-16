import type { DocKind, ParsedDocument, ParsedItem } from '../types';
import type { Row } from './layout';
import { CHINESE_AMOUNT_RE, compact, parseAmount, toIsoDate } from './normalize';

interface Candidate {
  page: number;
  y: number;
  x: number;
  value: string;
}

interface Header {
  nameX: number;
  specX?: number;
  hasTaxRate: boolean;
  hasTaxAmount: boolean;
}

const NAME_STOP = /(?:统一社会信用代码|纳税人识别号|税号|地址|开户行|账号|电话)/;

function cleanName(raw: string): string {
  const head = raw.replace(/^[:：\s]+/, '').split(NAME_STOP)[0] ?? '';
  return head.replace(/[\s:：]+$/, '').trim();
}

function isReasonableName(value: string): boolean {
  if (value.length < 2 || value.length > 50) return false;
  if (/名称|项目|货物|服务|规格|合计/.test(value)) return false;
  return /[\u4e00-\u9fa5A-Za-z0-9()（）]/.test(value);
}

function orderCandidates(list: Candidate[]): Candidate[] {
  const seen = new Set<string>();
  return [...list]
    .sort((a, b) => a.page - b.page || b.y - a.y || a.x - b.x)
    .filter((c) => (seen.has(c.value) ? false : (seen.add(c.value), true)));
}

function findInvoiceNumber(rows: Row[]): string | undefined {
  for (const row of rows) {
    const matched = row.compact.match(/(?:发票号码|发票号|票号)[:：]?([0-9]{8,20})/);
    if (matched?.[1]) return matched[1];
  }
  return undefined;
}

function findDate(rows: Row[]): string | undefined {
  for (const row of rows) {
    const matched = row.compact.match(
      /(?:开票日期|开具日期|填开日期|日期)[:：]?(\d{4})[年./-](\d{1,2})[月./-](\d{1,2})/,
    );
    if (matched?.[1] && matched[2] && matched[3]) {
      return toIsoDate(Number(matched[1]), Number(matched[2]), Number(matched[3]));
    }
  }
  return undefined;
}

function collectNames(rows: Row[]): Candidate[] {
  const found: Candidate[] = [];
  for (const row of rows) {
    row.cells.forEach((cell, index) => {
      const matched = compact(cell.text).match(/名称[:：](.+)$/);
      if (!matched) return;
      let value = cleanName(matched[1] ?? '');
      if (!value) {
        const next = row.cells[index + 1];
        if (next) value = cleanName(compact(next.text));
      }
      if (isReasonableName(value)) found.push({ page: row.page, y: row.y, x: cell.x, value });
    });
  }
  return orderCandidates(found);
}

function collectTaxIds(rows: Row[]): Candidate[] {
  const found: Candidate[] = [];
  for (const row of rows) {
    for (const cell of row.cells) {
      const matched = compact(cell.text).match(
        /(?:统一社会信用代码|纳税人识别号|纳税人识别码|税号)[/／]?[:：]?([0-9A-Z]{15,20})/,
      );
      if (matched?.[1]) found.push({ page: row.page, y: row.y, x: cell.x, value: matched[1] });
    }
  }
  return orderCandidates(found);
}

function findTotals(rows: Row[]): {
  totalAmount?: number;
  totalInWords?: string;
  amountExclTax?: number;
  taxAmount?: number;
} {
  let totalAmount: number | undefined;
  let totalInWords: string | undefined;
  let amountExclTax: number | undefined;
  let taxAmount: number | undefined;

  for (const row of rows) {
    if (!row.compact.includes('价税合计')) continue;

    const lower = row.compact.match(/小写[)）]?[¥￥]?([\d,]+\.\d{2})/);
    if (lower?.[1]) totalAmount = parseAmount(lower[1]);
    if (totalAmount === undefined) {
      const numbers = [...row.compact.matchAll(/[¥￥]?(-?[\d,]+\.\d{2})/g)]
        .map((m) => parseAmount(m[1]))
        .filter((n): n is number => n !== undefined);
      if (numbers.length > 0) totalAmount = numbers[numbers.length - 1];
    }

    const upperIndex = row.compact.indexOf('大写');
    if (upperIndex >= 0) {
      const tail = row.compact.slice(upperIndex + 2).split('小写')[0] ?? '';
      const words = tail.match(CHINESE_AMOUNT_RE);
      if (words?.[0]) totalInWords = words[0];
    }
  }

  for (const row of rows) {
    if (!row.compact.startsWith('合计')) continue;
    const numbers = [...row.compact.matchAll(/-?[\d,]+\.\d{2}/g)]
      .map((m) => parseAmount(m[0]))
      .filter((n): n is number => n !== undefined);
    if (numbers.length >= 2) {
      [amountExclTax, taxAmount] = [numbers[0], numbers[1]];
    } else if (numbers.length === 1) {
      amountExclTax = numbers[0];
    }
    break;
  }

  return { totalAmount, totalInWords, amountExclTax, taxAmount };
}

function findHeader(rows: Row[]): { index: number; header: Header } | undefined {
  for (let index = 0; index < rows.length; index += 1) {
    const row = rows[index];
    if (!row) continue;
    const text = row.compact;
    const isItemHeader =
      text.includes('项目名称') ||
      (text.includes('货物或应税劳务') && text.includes('名称')) ||
      (text.includes('服务名称') && text.includes('税额'));
    if (!isItemHeader) continue;

    const header: Header = { nameX: Number.POSITIVE_INFINITY, hasTaxRate: false, hasTaxAmount: false };
    for (const cell of row.cells) {
      const label = compact(cell.text);
      if (/项目名称|货物|服务名称/.test(label)) {
        if (cell.x < header.nameX) header.nameX = cell.x;
      } else if (label.includes('规格')) {
        header.specX = cell.x;
      } else if (label.includes('税率') || label.includes('征收')) {
        header.hasTaxRate = true;
      } else if (label.includes('税额')) {
        header.hasTaxAmount = true;
      }
    }
    if (header.nameX === Number.POSITIVE_INFINITY) header.nameX = row.cells[0]?.x ?? 0;
    return { index, header };
  }
  return undefined;
}

const AMOUNT_TEXT = /^[¥￥]?-?\d[\d,]*\.\d{2}$/;

function popCell(cells: TextCellHolder[]): string | undefined {
  return cells.pop()?.text;
}

type TextCellHolder = { x: number; right: number; text: string };

function parseItemRow(row: Row, header: Header): ParsedItem | undefined {
  const nameEndX = header.specX ?? (row.cells[1]?.x ?? Number.POSITIVE_INFINITY);
  const nameParts = row.cells.filter((cell) => cell.x < nameEndX - 0.5);
  const name = nameParts
    .map((cell) => cell.text)
    .join('')
    .replace(/\s+/g, '')
    .trim();
  if (!name || name.length > 80 || /项目名称|规格型号/.test(name)) return undefined;

  const rest: TextCellHolder[] = row.cells
    .filter((cell) => cell.x >= nameEndX - 0.5)
    .map((cell) => ({ x: cell.x, right: cell.right, text: cell.text.replace(/\s+/g, '') }));

  const item: ParsedItem = { name };

  if (header.hasTaxAmount) {
    const cell = popCell(rest);
    if (cell && AMOUNT_TEXT.test(cell)) item.taxAmount = parseAmount(cell);
    else if (cell) rest.push({ x: 0, right: 0, text: cell });
  }
  if (header.hasTaxRate) {
    const cell = popCell(rest);
    if (cell && (/^\d+(?:\.\d+)?%$/.test(cell) || /免税|不征税/.test(cell))) item.taxRate = cell;
    else if (cell) rest.push({ x: 0, right: 0, text: cell });
  }

  const amountCell = popCell(rest);
  if (amountCell && AMOUNT_TEXT.test(amountCell)) item.amount = parseAmount(amountCell);

  const priceCell = popCell(rest);
  if (priceCell && AMOUNT_TEXT.test(priceCell)) item.unitPrice = parseAmount(priceCell);

  const quantityCell = popCell(rest);
  if (quantityCell && /^\d+(?:\.\d+)?$/.test(quantityCell)) item.quantity = Number(quantityCell);

  const unitCell = popCell(rest);
  if (unitCell && unitCell.length <= 6 && !/^[\d¥￥.,]/.test(unitCell)) item.unit = unitCell;

  const specCell = popCell(rest);
  if (specCell) item.spec = specCell;

  if (item.amount === undefined && item.taxAmount === undefined) return undefined;
  return item;
}

function collectItems(rows: Row[]): ParsedItem[] {
  const found = findHeader(rows);
  if (!found) return [];
  const items: ParsedItem[] = [];

  for (let index = found.index + 1; index < rows.length; index += 1) {
    const row = rows[index];
    if (!row) continue;
    const text = row.compact;
    if (!text) continue;
    if (/^(合计|价税合计|备注|开票人|收款人|复核人|销售方|购买方)/.test(text)) break;
    if (text.includes('征收率') || text.includes('项目名称')) continue;
    const item = parseItemRow(row, found.header);
    if (item) items.push(item);
  }
  return items;
}

function detectInvoiceType(rows: Row[]): string | undefined {
  const head = rows.slice(0, 20).map((row) => row.compact).join('|');
  if (/增值税专用发票/.test(head)) return '增值税专用发票';
  if (/增值税电子普通发票/.test(head)) return '增值税电子普通发票';
  if (/电子发票\(普通发票\)/.test(head) || /增值税普通发票/.test(head)) return '电子普通发票';
  if (/数电票|全电发票/.test(head)) return '数电票';
  if (/发票/.test(head)) return '发票';
  return undefined;
}

/** 解析增值税电子发票 / 数电票等发票类 PDF。 */
export function parseInvoice(
  rows: Row[],
  base: { fileName: string; pageCount: number; textLength: number },
): ParsedDocument {
  const warnings: string[] = [];
  const names = collectNames(rows);
  const taxIds = collectTaxIds(rows);
  const totals = findTotals(rows);
  const items = collectItems(rows);

  const number = findInvoiceNumber(rows);
  const date = findDate(rows);
  const buyerName = names[0]?.value;
  const sellerName = names[1]?.value;
  const buyerTaxId = taxIds[0]?.value;
  const sellerTaxId = taxIds[1]?.value;

  let { totalAmount, amountExclTax, taxAmount } = totals;
  if (totalAmount === undefined && amountExclTax !== undefined && taxAmount !== undefined) {
    totalAmount = Math.round((amountExclTax + taxAmount) * 100) / 100;
    warnings.push('未找到价税合计，已按金额+税额推算');
  }
  if (amountExclTax === undefined && totalAmount !== undefined && taxAmount !== undefined) {
    amountExclTax = Math.round((totalAmount - taxAmount) * 100) / 100;
  }
  if (
    totalAmount !== undefined &&
    amountExclTax !== undefined &&
    taxAmount !== undefined &&
    Math.abs(totalAmount - (amountExclTax + taxAmount)) > 0.02
  ) {
    warnings.push('价税合计与「金额+税额」不一致，请核对原件');
  }

  if (!number) warnings.push('未识别到发票号码');
  if (!date) warnings.push('未识别到开票日期');
  if (names.length < 2) warnings.push('购买方/销售方名称仅识别到部分');
  if (totalAmount === undefined) warnings.push('未识别到价税合计金额');
  if (items.length === 0) warnings.push('未识别到明细行');

  const hits = [number, date, buyerName, sellerName, totalAmount].filter(Boolean).length;
  const confidence = Math.round((hits / 5) * 100) / 100;

  return {
    fileName: base.fileName,
    kind: 'invoice' as DocKind,
    invoiceType: detectInvoiceType(rows),
    number,
    date,
    buyerName,
    buyerTaxId,
    sellerName,
    sellerTaxId,
    amountExclTax,
    taxAmount,
    totalAmount,
    totalInWords: totals.totalInWords,
    items,
    pageCount: base.pageCount,
    textLength: base.textLength,
    confidence,
    warnings,
  };
}
