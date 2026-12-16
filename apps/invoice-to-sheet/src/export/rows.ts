import type { ParsedDocument } from '../types';

export const SUMMARY_HEADERS = [
  '文件名',
  '类型',
  '票据号码',
  '开票日期',
  '购买方/付款方',
  '购买方税号',
  '销售方/收款方',
  '销售方税号',
  '金额(不含税)',
  '税额',
  '价税合计',
  '大写金额',
  '项目明细',
  '识别置信度',
  '提示',
] as const;

export const ITEM_HEADERS = [
  '文件名',
  '票据号码',
  '项目名称',
  '规格型号',
  '单位',
  '数量',
  '单价',
  '金额',
  '税率',
  '税额',
] as const;

export function summaryRow(doc: ParsedDocument): (string | number)[] {
  return [
    doc.fileName,
    doc.invoiceType ?? (doc.kind === 'invoice' ? '发票' : doc.kind === 'receipt' ? '收据' : '未知'),
    doc.number ?? '',
    doc.date ?? '',
    doc.buyerName ?? '',
    doc.buyerTaxId ?? '',
    doc.sellerName ?? '',
    doc.sellerTaxId ?? '',
    doc.amountExclTax ?? '',
    doc.taxAmount ?? '',
    doc.totalAmount ?? '',
    doc.totalInWords ?? '',
    doc.items.map((item) => item.name).join('；'),
    doc.confidence,
    doc.warnings.join('；'),
  ];
}

export function itemRows(doc: ParsedDocument): (string | number)[][] {
  return doc.items.map((item) => [
    doc.fileName,
    doc.number ?? '',
    item.name,
    item.spec ?? '',
    item.unit ?? '',
    item.quantity ?? '',
    item.unitPrice ?? '',
    item.amount ?? '',
    item.taxRate ?? '',
    item.taxAmount ?? '',
  ]);
}
