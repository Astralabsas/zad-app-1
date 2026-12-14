/**
 * نبض قراءة البنك من الخلفية (ZAD_BANK_WATCH): الموبايل بيبعت حالة القناة بمفتاح الجهاز من غير ما العميل يفتح
 * التطبيق، فيتسجّل `bank.<state>` في zad_product_events، والتريجر `zad_bank_off_tells` (20261107181900) هو اللي
 * بيحوّل off/stalled لرسالة البوت (واحدة في اليوم). مقفول افتراضياً: من غير الفلاج مفيش حاجة بتتكتب.
 */

export const bankWatchEnabled = (): boolean => Deno.env.get("ZAD_BANK_WATCH") === "1";

/** نفس أسامي `bankPulseEvent` في التطبيق. أي حاجة تانية null. */
export function bankPulseName(state: unknown): string | null {
  return typeof state === "string" && ["off", "flowing", "silent", "stalled"].includes(state) ? `bank.${state}` : null;
}

/** نفس الاسم مابيتسجلش تاني قبل كده المدة (زي kBankPulseEvery في التطبيق). */
export const BANK_PULSE_EVERY_MS = 12 * 3600 * 1000;

export function shouldRecordBankPulse(lastAtMs: number | null, nowMs: number): boolean {
  return lastAtMs === null || nowMs - lastAtMs >= BANK_PULSE_EVERY_MS;
}
