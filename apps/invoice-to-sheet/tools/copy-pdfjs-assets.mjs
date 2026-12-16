// 把 pdf.js 的 cmap / 标准字体拷到 public/pdfjs/，供浏览器端解析中日韩 CID 字体时使用。
// 这些文件只用于读取 PDF 文本层，不涉及网络请求。
import { cp, mkdir, rm } from 'node:fs/promises';
import { existsSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = dirname(dirname(fileURLToPath(import.meta.url)));
const src = join(root, 'node_modules', 'pdfjs-dist');
const dest = join(root, 'public', 'pdfjs');

if (!existsSync(src)) {
  console.error('[pdfjs] 未找到 node_modules/pdfjs-dist，请先执行 npm install');
  process.exit(1);
}

await rm(dest, { recursive: true, force: true });
await mkdir(dest, { recursive: true });
for (const sub of ['cmaps', 'standard_fonts']) {
  await cp(join(src, sub), join(dest, sub), { recursive: true });
}
console.log('[pdfjs] 已复制 cmaps / standard_fonts → public/pdfjs/');
