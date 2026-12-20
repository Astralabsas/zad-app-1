/** The fields of a Play subscription this decides by. */
export interface PaidState { expiryTimeMillis: string; paymentState?: number }

/**
 * Paid and not expired. `cancelReason` is deliberately not looked at: Play sets it as soon as the customer turns
 * auto-renewal off, while the period already paid for runs to its expiry. A refund or revoke moves the expiry back.
 */
export function isPaidPeriod(sub: PaidState, now: number): boolean {
  const paid = sub.paymentState === undefined || sub.paymentState === 1; // absent once cancelled, and in old replies
  return paid && Number(sub.expiryTimeMillis) > now;
}
