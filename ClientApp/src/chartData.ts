import type { ProductSnapshot } from "./models/Product";
export type Metric =
  | "price"
  | "ozonCardPrice"
  | "stocks"
  | "sales"
  | "rating"
  | "reviewCount";
export const metrics: { id: Metric; label: string; unit: string }[] = [
  { id: "price", label: "Цена товара", unit: "₽" },
  { id: "ozonCardPrice", label: "Цена по карте", unit: "₽" },
  { id: "stocks", label: "Остатки", unit: "шт." },
  { id: "sales", label: "Продажи между срезами", unit: "шт." },
  { id: "rating", label: "Рейтинг", unit: "из 5" },
  { id: "reviewCount", label: "Количество отзывов", unit: "шт." },
];
export const isoDay = (date: Date) =>
  `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, "0")}-${String(date.getDate()).padStart(2, "0")}`;
export const dayNumber = (day: string) =>
  Date.parse(`${day}T00:00:00Z`) / 86400000;
export const addDays = (day: string, count: number) =>
  new Date((dayNumber(day) + count) * 86400000).toISOString().slice(0, 10);
// End presets at the last observation, even if the demo was installed months ago.
export function latestChartDay(
  sources: { history: ProductSnapshot[] }[],
  today: string,
): string {
  let latest = -Infinity;
  const tomorrow = new Date(today + "T00:00:00");
  tomorrow.setDate(tomorrow.getDate() + 1);
  const limit = tomorrow.getTime();
  for (const { history } of sources) {
    for (const point of history) {
      const time = Date.parse(point.capturedAt);
      if (time > latest && time < limit) latest = time;
    }
  }
  return Number.isFinite(latest) ? isoDay(new Date(latest)) : today;
}

export interface Bucket {
  from: string;
  to: string;
  snapshot: ProductSnapshot | null;
  previous: ProductSnapshot | null;
}
export function periodBuckets(
  history: ProductSnapshot[],
  from: string,
  to: string,
  weekly: boolean,
): Bucket[] {
  const start = dayNumber(from),
    end = dayNumber(to);
  if (
    !Number.isFinite(start) ||
    !Number.isFinite(end) ||
    end < start ||
    end - start > 365
  )
    return [];
  const step = weekly ? 7 : 1;
  // Slot 0 holds the last observation before the selected range.
  const count = Math.floor((end - start) / step) + 1;
  const closing: (ProductSnapshot | null)[] = Array(count + 1).fill(null);
  const times = new Float64Array(count + 1).fill(-Infinity);
  for (const snapshot of history) {
    const date = new Date(snapshot.capturedAt);
    const time = date.getTime();
    if (!Number.isFinite(time)) continue;
    const day = Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()) / 86400000;
    if (day > end) continue;
    const slot = day < start ? 0 : 1 + Math.floor((day - start) / step);
    if (time > times[slot] ||
        (time === times[slot] && snapshot.id >= (closing[slot]?.id ?? -Infinity))) {
      closing[slot] = snapshot;
      times[slot] = time;
    }
  }

  const result: Bucket[] = [];
  let previous = closing[0];
  for (let i = 0; i < count; i++) {
    const snapshot = closing[i + 1];
    result.push({
      from: addDays(from, i * step),
      to: addDays(from, Math.min(end - start, (i + 1) * step - 1)),
      snapshot,
      previous,
    });
    previous = snapshot ?? previous;
  }
  return result;
}
export function metricValue(bucket: Bucket, metric: Metric): number | null {
  if (!bucket.snapshot) return null;
  if (metric !== "sales") return bucket.snapshot[metric];
  if (!bucket.previous) return null;
  const delta = bucket.snapshot.soldUnits - bucket.previous.soldUnits;
  return delta < 0 ? null : delta;
}
export function precedingPeriod(from: string, to: string) {
  const length = dayNumber(to) - dayNumber(from) + 1;
  if (!Number.isFinite(length) || length <= 0 || length > 366)
    return { from, to };
  return { from: addDays(from, -length), to: addDays(from, -1) };
}
export function valueSummary(values: (number | null)[]) {
  const available = values.filter((value): value is number => value !== null);
  return {
    min: available.length ? Math.min(...available) : null,
    max: available.length ? Math.max(...available) : null,
    change:
      available.length >= 2 && available[0] !== 0
        ? ((available.at(-1)! - available[0]) / available[0]) * 100
        : null,
  };
}
