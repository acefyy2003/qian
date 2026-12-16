// 用本机 Chrome/Chromium 把合成样张 HTML 打成带文本层的 PDF，供 e2e 测试与「载入示例」使用。
// 用法：npm run make:sample  (或 node tools/make-sample-invoice.mjs)
import { execFileSync } from 'node:child_process';
import { existsSync, mkdirSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const root = dirname(dirname(fileURLToPath(import.meta.url)));
const html = join(root, 'tests', 'fixtures', 'sample-invoice.html');
const outDir = join(root, 'public', 'samples');
const out = join(outDir, 'sample-invoice.pdf');

const candidates = [
  process.env.CHROME_PATH,
  '/opt/google/chrome/chrome',
  '/usr/bin/google-chrome-stable',
  '/usr/bin/google-chrome',
  '/usr/bin/chromium',
  '/usr/local/bin/chromium',
].filter(Boolean);

const chrome = candidates.find((p) => existsSync(p));
if (!chrome) {
  console.error('未找到 Chrome/Chromium，请设置 CHROME_PATH 后重试');
  process.exit(1);
}

mkdirSync(outDir, { recursive: true });
execFileSync(
  chrome,
  [
    '--headless=new',
    '--disable-gpu',
    '--no-sandbox',
    '--no-pdf-header-footer',
    `--print-to-pdf=${resolve(out)}`,
    pathToFileURL(html).href,
  ],
  { stdio: 'inherit' },
);
console.log(`[sample] 已生成 ${out}`);
