/** 一个文本片段（pdf.js 的 textContent item 简化版），坐标单位为 PDF 用户空间点。 */
export interface TextItem {
  page: number;
  text: string;
  x: number;
  y: number;
  width: number;
  height: number;
}

/** 同一水平线上的文本片段集合。 */
export interface TextLine {
  page: number;
  y: number;
  items: TextItem[];
  text: string;
}

/** 一行里被较大空白分隔出的单元格，用来还原表格列。 */
export interface TextCell {
  x: number;
  right: number;
  text: string;
  items: TextItem[];
}

export interface ExtractedText {
  pageCount: number;
  items: TextItem[];
  lines: TextLine[];
  /** 去掉空白后的字符数，用于判断是否有文本层。 */
  textLength: number;
}

export type DocKind = 'invoice' | 'receipt' | 'unknown';

export interface ParsedItem {
  name: string;
  spec?: string;
  unit?: string;
  quantity?: number;
  unitPrice?: number;
  amount?: number;
  taxRate?: string;
  taxAmount?: number;
}

export interface ParsedDocument {
  fileName: string;
  kind: DocKind;
  invoiceType?: string;
  /** 发票号码 / 收据编号 */
  number?: string;
  /** YYYY-MM-DD */
  date?: string;
  buyerName?: string;
  buyerTaxId?: string;
  sellerName?: string;
  sellerTaxId?: string;
  /** 不含税金额合计 */
  amountExclTax?: number;
  taxAmount?: number;
  /** 价税合计 */
  totalAmount?: number;
  totalInWords?: string;
  payee?: string;
  items: ParsedItem[];
  pageCount: number;
  textLength: number;
  /** 0~1，核心字段命中比例 */
  confidence: number;
  warnings: string[];
}
