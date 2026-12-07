// الحقيقة: محاكاة المخزن والفلوس يوم بيوم من تعريف البيت. مش منطق منتج، ده «الواقع» اللي بنقيس قصاده.
// قاعدة البيت: لو الموجود أقل من استهلاك النهارده بيشتري [pack] (لو الفلوس تكفي). مفتوحة: مابيتأثرش باقتراحات زاد.
import { HISTORY_DAYS, type Household, type Item, SIM_DAYS, SIM_START } from "./households.ts";

const DAY = 86_400_000;
export const dateOf = (d: number) => new Date(Date.parse(`${SIM_START}T00:00:00Z`) + d * DAY).toISOString().slice(0, 10);
export const at = (d: number, hhmm: string) => `${dateOf(d)}T${hhmm}:00Z`;

/** الويك إند (جمعة وسبت) استهلاكه أعلى ٣٠٪. */
export function useOn(item: Item, d: number): number {
  const dow = new Date(`${dateOf(d)}T00:00:00Z`).getUTCDay();
  return item.use * (dow === 5 || dow === 6 ? 1.3 : 1);
}

export const priceOn = (item: Item, d: number) =>
  item.priceUp !== undefined && item.priceUpDay !== undefined && d >= item.priceUpDay ? item.priceUp : item.price;

export interface DayItem {
  /** الموجود بعد استهلاك اليوم. */
  stock: number;
  bought: number;
  paid: number;
  /** كام يوم لسه يكفي من آخر اليوم من غير شرا جديد (كسور). */
  daysLeft: number;
  /** أول يوم مايكفيش فيه استهلاكه (من غير شرا). */
  runOutDate: string;
}

export interface Truth {
  days: number[];
  items: Map<string, Map<number, DayItem>>;
  /** فلوس البيت آخر اليوم. */
  cash: Map<number, number>;
}

function projection(item: Item, stock: number, d: number): { daysLeft: number; runOutDate: string } {
  let left = stock;
  for (let k = 1; k <= 365; k++) {
    const u = useOn(item, d + k);
    if (left < u) return { daysLeft: Math.round((k - 1 + left / u) * 100) / 100, runOutDate: dateOf(d + k) };
    left -= u;
  }
  return { daysLeft: 365, runOutDate: dateOf(d + 365) };
}

export function simulate(h: Household): Truth {
  const days: number[] = [];
  const items = new Map<string, Map<number, DayItem>>(h.items.map((i) => [i.name, new Map()]));
  const cash = new Map<number, number>();
  const stock = new Map(h.items.map((i) => [i.name, i.start]));
  let money = h.cash;
  for (let d = -HISTORY_DAYS; d < SIM_DAYS; d++) {
    days.push(d);
    money += h.income.filter((x) => x.day === d).reduce((s, x) => s + x.amount, 0);
    for (const item of h.items) {
      let have = stock.get(item.name)!;
      const u = useOn(item, d);
      let bought = 0;
      let paid = 0;
      const cost = item.pack * priceOn(item, d);
      if (have < u && item.pack > 0 && money >= cost) {
        bought = item.pack;
        paid = priceOn(item, d);
        have += bought;
        money -= cost;
      }
      have = Math.max(0, Math.round((have - u) * 1000) / 1000);
      stock.set(item.name, have);
      items.get(item.name)!.set(d, { stock: have, bought, paid, ...projection(item, have, d) });
    }
    cash.set(d, Math.round(money * 100) / 100);
  }
  return { days, items, cash };
}

/** أقراص الدوا الفعلية آخر يوم [d] (البيت مابيجددش جوه الـ١٤ يوم: التجديد هو القرار المطلوب). */
export function pillsLeft(m: Household["medicines"][number], d: number): number {
  let taken = 0;
  for (let k = 0; k <= d; k++) if (!m.missed.includes(k)) taken += m.perDay;
  return Math.max(0, m.onHand - taken);
}
