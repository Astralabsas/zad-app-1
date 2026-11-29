/**
 * محفظة لكل فرد بعملتها (ZAD_FAMILY_PLAN P4.3 — الجزء الصافي بس، من غير migration).
 * «وضع السفر» = سمة مؤقتة ليها بداية ونهاية وعملة وحد يومي. دوال صافية.
 * مفيش تحويل عملات هنا خالص: لو العملات مختلفة بنرجّع mismatch، مابنحوّلش.
 */

export interface Wallet {
  memberId: string;
  currency: string;
  balance: number;
}

export interface TravelMode {
  memberId: string;
  /** بداية ونهاية الفترة (شاملة الاتنين). */
  startDate: Date;
  endDate: Date;
  currency: string;
  dailyLimit: number;
}

export type SpendResult =
  | { ok: true; wallet: Wallet }
  | { ok: false; reason: "currency_mismatch" | "overdraft" };

function assertAmount(n: number, name: string): void {
  if (!Number.isFinite(n) || n < 0) {
    throw new RangeError(`${name} لازم يكون رقم موجب أو صفر`);
  }
}

/** بيخصم من المحفظة لو العملة نفسها ومفيش سحب على المكشوف. الفشل مابيغيّرش الرصيد. */
export function spendFromWallet(wallet: Wallet, amount: number, currency: string): SpendResult {
  assertAmount(amount, "amount");
  if (wallet.currency !== currency) return { ok: false, reason: "currency_mismatch" };
  if (amount > wallet.balance) return { ok: false, reason: "overdraft" };
  return { ok: true, wallet: { ...wallet, balance: wallet.balance - amount } };
}

/** أول وضع سفر شغال دلوقتي (البداية والنهاية شاملين). الأوضاع المنتهية أو اللي لسه مابدأتش بتتجاهل. */
export function activeTravelMode(modes: readonly TravelMode[], now: Date): TravelMode | null {
  const t = now.getTime();
  return modes.find((m) => m.startDate.getTime() <= t && t <= m.endDate.getTime()) ?? null;
}

/**
 * ترتيب المحافظ: محفظة الفرد اللي عنده وضع سفر شغال تيجي الأولاني، والباقي بترتيبه الأصلي.
 * المحفظة اللي بتتقدّم هي اللي بعملة وضع السفر بس؛ لو مفيش محفظة بالعملة دي مابنعملش واحدة.
 */
export function walletView(
  wallets: readonly Wallet[],
  modes: readonly TravelMode[],
  now: Date,
): Wallet[] {
  const travel = activeTravelMode(modes, now);
  if (!travel) return [...wallets];
  const isTravel = (w: Wallet) => w.memberId === travel.memberId && w.currency === travel.currency;
  return [...wallets.filter(isTravel), ...wallets.filter((w) => !isTravel(w))];
}

/** الباقي من الحد اليومي لوضع السفر. مابيرجعش سالب. */
export function travelDailyRemaining(mode: TravelMode, spentToday: number): number {
  assertAmount(spentToday, "spentToday");
  return Math.max(0, mode.dailyLimit - spentToday);
}
