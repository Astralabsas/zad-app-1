// money.ts — كام خانة عشرية للعملة (1.7). الدينار الكويتي وأخواته ٣ خانات (فلس)، والباقي ٢.
// نفس الخريطة في SQL (zad_money_decimals) وفي Flutter (core/money/money.dart): غيّر الثلاثة مع بعض.

const THREE_DECIMALS = new Set(["KWD", "BHD", "OMR", "JOD", "TND", "IQD", "LYD"]);

/** عملة معروفة ⇒ ٣ لو من اللي فوق وإلا ٢. عملة مش معروفة (null/فاضية) ⇒ ٣ (ما نقصّش فلس). */
export function moneyDecimals(currency?: string | null): number {
  const c = (currency ?? "").trim().toUpperCase();
  if (c === "") return 3;
  return THREE_DECIMALS.has(c) ? 3 : 2;
}

/** تقريب مبلغ بدقة عملته، والنص بيتقرّب لأعلى عند النص (نفس Math.round القديمة). */
export function roundMoney(x: number, currency?: string | null): number {
  const f = 10 ** moneyDecimals(currency);
  return Math.round(x * f) / f;
}
