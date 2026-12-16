// 调试用：把 PDF 的文本层按行打印出来，便于核对解析规则。
// 用法：node tools/dump-text.mjs public/samples/sample-invoice.pdf
import { readFile } from 'node:fs/promises';
import { getDocument } from 'pdfjs-dist/legacy/build/pdf.mjs';

const file = process.argv[2];
if (!file) {
  console.error('用法: node tools/dump-text.mjs <file.pdf>');
  process.exit(1);
}

const data = new Uint8Array(await readFile(file));
const doc = await getDocument({ data, isEvalSupported: false, useSystemFonts: false }).promise;
console.log('pages:', doc.numPages);

for (let p = 1; p <= doc.numPages; p++) {
  const page = await doc.getPage(p);
  const content = await page.getTextContent();
  const items = content.items
    .filter((it) => 'str' in it && it.str.trim())
    .map((it) => ({
      text: it.str,
      x: Math.round(it.transform[4] * 10) / 10,
      y: Math.round(it.transform[5] * 10) / 10,
      w: Math.round(it.width * 10) / 10,
      h: Math.round(it.height * 10) / 10,
    }));
  items.sort((a, b) => b.y - a.y || a.x - b.x);
  console.log(`\n--- page ${p} (${items.length} items) ---`);
  for (const it of items) {
    console.log(`y=${String(it.y).padStart(6)} x=${String(it.x).padStart(6)} w=${String(it.w).padStart(6)} | ${it.text}`);
  }
}
