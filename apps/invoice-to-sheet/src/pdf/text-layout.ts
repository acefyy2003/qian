import type { TextItem, TextLine } from '../types';

/** 拼接同一行内的片段：中文单字之间不插空格，列与列之间按间隙补一个空格。 */
export function joinItems(items: TextItem[]): string {
  let text = '';
  let prevRight = 0;
  for (const item of items) {
    const gap = item.x - prevRight;
    if (text && gap > Math.max(1.2, item.height * 0.4)) text += ' ';
    text += item.text;
    prevRight = item.x + item.width;
  }
  return text;
}

/** 把零散字符按 y 坐标聚成行，再按 x 排序拼成文本。 */
export function groupLines(items: TextItem[], tolerance = 2.5): TextLine[] {
  const sorted = [...items].sort((a, b) => a.page - b.page || b.y - a.y || a.x - b.x);
  const lines: TextLine[] = [];

  for (const item of sorted) {
    const last = lines[lines.length - 1];
    if (last && last.page === item.page && Math.abs(last.y - item.y) <= tolerance) {
      last.items.push(item);
    } else {
      lines.push({ page: item.page, y: item.y, items: [item], text: '' });
    }
  }

  for (const line of lines) {
    line.items.sort((a, b) => a.x - b.x);
    line.text = joinItems(line.items);
  }
  return lines;
}
