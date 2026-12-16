import { describe, expect, it } from 'vitest';
import { parseDocument } from '../src/parse';
import type { ExtractedText, TextLine } from '../src/types';

function line(text: string, y: number): TextLine {
  return {
    page: 1,
    y,
    text,
    items: [{ page: 1, text, x: 0, y, width: text.length * 8, height: 10 }],
  };
}

function extracted(lines: TextLine[]): ExtractedText {
  return {
    pageCount: 1,
    items: lines.flatMap((item) => item.items),
    lines,
    textLength: lines.reduce((sum, item) => sum + item.text.replace(/\s+/g, '').length, 0),
  };
}

describe('文档类型与兜底', () => {
  it('收据：编号 / 日期 / 付款单位 / 金额 / 收款单位', () => {
    const doc = parseDocument(
      'receipt.pdf',
      extracted([
        line('收款收据', 760),
        line('收据编号：NO-2026-00123', 730),
        line('日期：2026年11月02日', 710),
        line('付款单位：北京示例文化有限公司', 680),
        line('收款单位：上海青禾设计工作室', 660),
        line('合计金额：¥3,600.00', 620),
        line('收款人：王五', 590),
      ]),
    );

    expect(doc.kind).toBe('receipt');
    expect(doc.invoiceType).toBe('收据');
    expect(doc.number).toBe('NO-2026-00123');
    expect(doc.date).toBe('2026-11-02');
    expect(doc.buyerName).toBe('北京示例文化有限公司');
    expect(doc.sellerName).toBe('上海青禾设计工作室');
    expect(doc.totalAmount).toBe(3600);
    expect(doc.confidence).toBe(1);
  });

  it('无文本层（扫描件）→ 给出 OCR 提示而不是瞎猜', () => {
    const doc = parseDocument('scan.pdf', {
      pageCount: 2,
      items: [],
      lines: [],
      textLength: 0,
    });
    expect(doc.kind).toBe('unknown');
    expect(doc.confidence).toBe(0);
    expect(doc.warnings[0]).toContain('OCR');
  });

  it('既不像发票也不像收据 → 明确提示无法判断', () => {
    const doc = parseDocument('other.pdf', extracted([line('这是一份普通合同文本，没有任何票据字样。', 700)]));
    expect(doc.kind).toBe('unknown');
    expect(doc.warnings[0]).toContain('未能判断文档类型');
  });
});
