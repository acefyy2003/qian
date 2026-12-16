import { readFile } from 'node:fs/promises';
import { describe, expect, it } from 'vitest';
import { extractText } from '../src/pdf/extract';
import { parseDocument } from '../src/parse';

async function parseSample(): Promise<ReturnType<typeof parseDocument>> {
  const file = await readFile(new URL('../public/samples/sample-invoice.pdf', import.meta.url));
  const extracted = await extractText(new Uint8Array(file));
  return parseDocument('sample-invoice.pdf', extracted);
}

describe('PDF 文本层提取 + 规则解析（真实 PDF e2e）', () => {
  it('能从合成数电票样本中提取出核心字段', async () => {
    const doc = await parseSample();

    expect(doc.kind).toBe('invoice');
    expect(doc.pageCount).toBe(1);
    expect(doc.textLength).toBeGreaterThan(100);
    expect(doc.number).toBe('24312000000012345678');
    expect(doc.date).toBe('2026-03-15');
    expect(doc.buyerName).toBe('杭州云帆科技有限公司');
    expect(doc.sellerName).toBe('上海青禾设计工作室');
    expect(doc.buyerTaxId).toBe('91330100MA2AB1CD2E');
    expect(doc.sellerTaxId).toBe('91310000MA1FL8XX2B');
    expect(doc.amountExclTax).toBe(15000);
    expect(doc.taxAmount).toBe(900);
    expect(doc.totalAmount).toBe(15900);
    expect(doc.totalInWords).toContain('壹万伍仟玖佰圆整');
    expect(doc.confidence).toBe(1);
    expect(doc.warnings).toEqual([]);
  });

  it('能解析明细行（名称 / 金额 / 税率 / 税额）', async () => {
    const doc = await parseSample();
    expect(doc.items).toHaveLength(2);
    expect(doc.items[0]).toMatchObject({
      name: '设计服务费',
      amount: 12000,
      taxRate: '6%',
      taxAmount: 720,
    });
    expect(doc.items[1]).toMatchObject({
      name: '技术服务费',
      amount: 3000,
      taxRate: '6%',
      taxAmount: 180,
    });
  });
});
