// 文本归一化：PDF 文本层常见的「康熙部首 / CJK 部首补充」会把「方」写成「⽅」，
// 直接用正则匹配会失败，因此先做 NFKC，再补齐 NFKC 不处理的部首补充区字符。
const RADICAL_MAP: Record<string, string> = {
  '⻄': '西',
  '⻅': '见',
  '⻆': '角',
  '⻈': '讠',
  '⻉': '贝',
  '⻊': '足',
  '⻋': '车',
  '⻌': '辶',
  '⻍': '辶',
  '⻎': '辶',
  '⻏': '阝',
  '⻓': '长',
  '⻔': '门',
  '⻖': '阝',
  '⻗': '雨',
  '⻘': '青',
  '⻙': '韦',
  '⻚': '页',
  '⻛': '风',
  '⻜': '飞',
  '⻝': '食',
  '⻟': '食',
  '⻢': '马',
  '⻣': '骨',
  '⻤': '鬼',
  '⻥': '鱼',
  '⻦': '鸟',
  '⻧': '卤',
  '⻨': '麦',
  '⻩': '黄',
  '⻪': '黾',
  '⻬': '齐',
  '⻮': '齿',
  '⻯': '龙',
  '⻰': '龙',
  '⻳': '龟',
};

/** 统一全角/半角、去部首化、压缩空白，便于正则匹配。 */
export function normalizeText(input: string): string {
  let text = input.normalize('NFKC');
  text = Array.from(text, (char) => RADICAL_MAP[char] ?? char).join('');
  return text.replace(/\s+/g, ' ').trim();
}

/** 去掉所有空白，用于「标签:值」跨单元格拼接后的匹配。 */
export function compact(input: string): string {
  return normalizeText(input).replace(/\s+/g, '');
}

/** 解析金额字符串，支持 ¥、千分位、负号。 */
export function parseAmount(raw: string | undefined): number | undefined {
  if (!raw) return undefined;
  const cleaned = raw.replace(/[¥￥,,\s]/g, '');
  const matched = cleaned.match(/-?\d+(?:\.\d+)?/);
  if (!matched) return undefined;
  const value = Number(matched[0]);
  return Number.isFinite(value) ? value : undefined;
}

/** 输出 YYYY-MM-DD，越界返回 undefined。 */
export function toIsoDate(year: number, month: number, day: number): string | undefined {
  if (year < 1990 || year > 2100 || month < 1 || month > 12 || day < 1 || day > 31) return undefined;
  return `${year}-${String(month).padStart(2, '0')}-${String(day).padStart(2, '0')}`;
}

/** 中文大写金额，仅做展示，不做换算。 */
export const CHINESE_AMOUNT_RE = /[零壹贰叁肆伍陆柒捌玖拾佰仟万亿圆元角分整正]+/;
