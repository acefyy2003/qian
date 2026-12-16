import * as XLSX from 'xlsx';
import type { ParsedDocument } from '../types';
import { ITEM_HEADERS, SUMMARY_HEADERS, itemRows, summaryRow } from './rows';

const XLSX_MIME = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

function setWidths(sheet: XLSX.WorkSheet, widths: number[]): void {
  sheet['!cols'] = widths.map((wch) => ({ wch }));
}

/** 生成 Excel 工作簿：汇总表 + 明细表（Pro 功能）。 */
export function recordsToXlsx(records: ParsedDocument[]): Blob {
  const workbook = XLSX.utils.book_new();

  const summary = XLSX.utils.aoa_to_sheet([
    [...SUMMARY_HEADERS],
    ...records.map((record) => summaryRow(record)),
  ]);
  setWidths(summary, [24, 12, 22, 12, 26, 22, 26, 22, 14, 12, 14, 24, 30, 10, 40]);
  XLSX.utils.book_append_sheet(workbook, summary, '汇总');

  const detailRows = records.flatMap((record) => itemRows(record));
  const detail = XLSX.utils.aoa_to_sheet([[...ITEM_HEADERS], ...detailRows]);
  setWidths(detail, [24, 22, 28, 14, 8, 10, 12, 14, 10, 12]);
  XLSX.utils.book_append_sheet(workbook, detail, '明细');

  const buffer = XLSX.write(workbook, { bookType: 'xlsx', type: 'array' }) as ArrayBuffer;
  return new Blob([buffer], { type: XLSX_MIME });
}
