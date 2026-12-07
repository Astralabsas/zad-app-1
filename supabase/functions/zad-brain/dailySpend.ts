// معدل الصرف اليومي اللي الحلم الليلي بيحفظه: مصروفات بس، مقسومة على الأيام اللي فعلاً غطّتها.
import { isSpend } from "./billAnomaly.ts";

export const SPEND_WINDOW_DAYS = 30;
const MIN_EXPENSES = 5;
// أقل من أسبوع تاريخ = مشتريات يوم واحد تبان كأنها معدل يومي.
const MIN_SPAN_DAYS = 7;
const DAY_MS = 86_400_000;

export interface SpendRow {
  amount: number | string | null;
  is_expense: boolean | null;
  txn_kind: string | null;
  created_at: string;
}

/** null لو الداتا ماتكفيش. الأيام = من أقدم مصروف جوه النافذة لحد النهارده، شاملين. */
export function averageDailySpend(rows: SpendRow[], now: Date): number | null {
  const today = Math.floor(now.getTime() / DAY_MS);
  let total = 0;
  let count = 0;
  let oldest = today;
  for (const row of rows) {
    const amount = Number(row.amount);
    const day = Math.floor(Date.parse(row.created_at) / DAY_MS);
    const age = today - day;
    if (!isSpend(row as Parameters<typeof isSpend>[0]) || !(amount > 0) || !(age >= 0 && age < SPEND_WINDOW_DAYS)) continue;
    total += amount;
    count++;
    oldest = Math.min(oldest, day);
  }
  const span = today - oldest + 1;
  if (count < MIN_EXPENSES || span < MIN_SPAN_DAYS) return null;
  return total / span;
}
