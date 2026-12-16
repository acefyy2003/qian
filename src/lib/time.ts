/** 统一使用 Asia/Shanghai（UTC+8，无夏令时）做「日/月」配额切分，避免服务器时区差异。 */
const CST_OFFSET_MS = 8 * 60 * 60 * 1000;

const pad = (n: number) => String(n).padStart(2, "0");

export function cstParts(date: Date = new Date()) {
  const t = new Date(date.getTime() + CST_OFFSET_MS);
  return {
    year: t.getUTCFullYear(),
    month: t.getUTCMonth() + 1,
    day: t.getUTCDate(),
    hour: t.getUTCHours(),
    minute: t.getUTCMinutes(),
  };
}

export function cstDayKey(date: Date = new Date()): string {
  const p = cstParts(date);
  return `${p.year}-${pad(p.month)}-${pad(p.day)}`;
}

export function cstMonthKey(date: Date = new Date()): string {
  const p = cstParts(date);
  return `${p.year}-${pad(p.month)}`;
}

/** 当天 00:00（东八区）对应的 UTC 时间 */
export function cstDayStart(date: Date = new Date()): Date {
  const p = cstParts(date);
  return new Date(Date.UTC(p.year, p.month - 1, p.day) - CST_OFFSET_MS);
}
