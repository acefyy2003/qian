import { joinItems } from '../pdf/text-layout';
import type { TextCell, TextLine } from '../types';
import { compact } from './normalize';

/** 把一行切成单元格：相邻片段水平间隙超过 gap 点即视为跨列。 */
export function splitCells(line: TextLine, gap = 15): TextCell[] {
  const items = [...line.items].sort((a, b) => a.x - b.x);
  const cells: TextCell[] = [];
  let current: TextCell | undefined;

  for (const item of items) {
    if (current && item.x - current.right <= gap) {
      current.items.push(item);
      current.right = Math.max(current.right, item.x + item.width);
      current.text = joinItems(current.items);
    } else {
      current = {
        x: item.x,
        right: item.x + item.width,
        text: item.text,
        items: [item],
      };
      cells.push(current);
    }
  }
  return cells;
}

export interface Row {
  page: number;
  y: number;
  text: string;
  compact: string;
  cells: TextCell[];
}

/** 文本行 → 带单元格与压缩文本的行，供各字段规则复用。 */
export function toRows(lines: TextLine[]): Row[] {
  return lines.map((line) => ({
    page: line.page,
    y: line.y,
    text: line.text,
    compact: compact(line.text),
    cells: splitCells(line),
  }));
}
