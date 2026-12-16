import { readFile } from 'node:fs/promises';
import * as XLSX from 'xlsx';
import { beforeAll, describe, expect, it } from 'vitest';
import { recordsToCsv } from '../src/export/csv';
import { recordsToXlsx } from '../src/export/xlsx';
import { parseDocument } from '../src/parse';
import { extractText } from '../src/pdf/extract';
import type { ParsedDocument } from '../src/types';

let doc: ParsedDocument;

beforeAll(async () => {
  const file = await readFile(new URL('../public/samples/sample-invoice.pdf', import.meta.url));
  const extracted = await extractText(new Uint8Array(file));
  doc = parseDocument('sample-invoice.pdf', extracted);
});

describe('导出', () => {
  it('CSV：带 BOM、中文表头、金额与明细摘要', () => {
    const csv = recordsToCsv([doc]);
    expect(csv.charCodeAt(0)).toBe(0xfeff);
    const lines = csv.replace(/^\uFEFF/, '').trim().split('\r\n');
    expect(lines[0]).toContain('文件名');
    expect(lines[0]).toContain('价税合计');
    expect(lines[1]).toContain('24312000000012345678');
    expect(lines[1]).toContain('杭州云帆科技有限公司');
    expect(lines[1]).toContain('15900');
    expect(lines[1]).toContain('设计服务费');
  });

  it('Excel：汇总表 + 明细表，数值保持为数字', async () => {
    const blob = recordsToXlsx([doc]);
    const workbook = XLSX.read(await blob.arrayBuffer(), { type: 'array' });
    expect(workbook.SheetNames).toEqual(['汇总', '明细']);

    const summary = XLSX.utils.sheet_to_json<Record<string, unknown>>(workbook.Sheets['汇总']!);
    expect(summary).toHaveLength(1);
    expect(summary[0]?.['票据号码']).toBe('24312000000012345678');
    expect(summary[0]?.['价税合计']).toBe(15900);
    expect(summary[0]?.['购买方/付款方']).toBe('杭州云帆科技有限公司');

    const detail = XLSX.utils.sheet_to_json<Record<string, unknown>>(workbook.Sheets['明细']!);
    expect(detail).toHaveLength(2);
    expect(detail[0]?.['项目名称']).toBe('设计服务费');
    expect(detail[0]?.['税额']).toBe(720);
  });
});
