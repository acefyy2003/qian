import { getDocument, GlobalWorkerOptions } from 'pdfjs-dist';
import workerUrl from 'pdfjs-dist/build/pdf.worker.min.mjs?url';
import type { ExtractedText, TextItem } from '../types';
import { groupLines } from './text-layout';

// 浏览器中让 pdf.js 使用 Vite 打包出的同源 worker；Node（测试环境）走 pdf.js 自带 fake worker。
if (typeof window !== 'undefined') {
  GlobalWorkerOptions.workerSrc = workerUrl;
}

const BASE_URL = import.meta.env.BASE_URL ?? '/';

interface RawItem {
  str?: string;
  transform?: number[];
  width?: number;
  height?: number;
}

/** 从 PDF 二进制中提取文本层，按视觉行分组。整个过程只在内存中进行。 */
export async function extractText(
  data: ArrayBuffer | Uint8Array,
  onProgress?: (done: number, total: number) => void,
): Promise<ExtractedText> {
  const task = getDocument({
    data: data instanceof Uint8Array ? data : new Uint8Array(data),
    // 禁止 eval，配合 CSP；不使用系统字体渲染，只取文本。
    isEvalSupported: false,
    useSystemFonts: false,
    cMapUrl: `${BASE_URL}pdfjs/cmaps/`,
    cMapPacked: true,
    standardFontDataUrl: `${BASE_URL}pdfjs/standard_fonts/`,
  });

  const doc = await task.promise;
  const pageCount = doc.numPages;
  const items: TextItem[] = [];

  try {
    for (let page = 1; page <= pageCount; page += 1) {
      const pdfPage = await doc.getPage(page);
      const content = await pdfPage.getTextContent();
      for (const raw of content.items as RawItem[]) {
        const text = raw.str;
        if (!text || !text.trim()) continue;
        const transform = raw.transform ?? [];
        items.push({
          page,
          text,
          x: transform[4] ?? 0,
          y: transform[5] ?? 0,
          width: raw.width ?? 0,
          height: raw.height ?? 10,
        });
      }
      pdfPage.cleanup();
      onProgress?.(page, doc.numPages);
    }
  } finally {
    await doc.destroy();
  }

  const lines = groupLines(items);
  const textLength = lines.reduce((sum, line) => sum + line.text.replace(/\s+/g, '').length, 0);
  return { pageCount, items, lines, textLength };
}
