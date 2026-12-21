export interface PayerCandidate {
  userId: string;
  holdsMoney: boolean;
  minor: boolean;
  headroomEgp: number | null;
}

export function pickPayer(
  amountEgp: number,
  cands: readonly PayerCandidate[],
  requesterId: string,
): { payerId: string | null; why: string } {
  // Rule 1: Drop minors
  const adults = cands.filter((c) => !c.minor);

  // Rule 2: If amount is NaN or <= 0
  if (Number.isNaN(amountEgp) || amountEgp <= 0) {
    return { payerId: null, why: "المبلغ مش واضح" };
  }

  // Rule 3: Among holdsMoney with headroomEgp != null and >= amount: pick the largest headroom (tie: input order)
  const holdersWithEnough = adults.filter(
    (c) =>
      c.holdsMoney && c.headroomEgp !== null && c.headroomEgp >= amountEgp,
  );

  if (holdersWithEnough.length > 0) {
    let best = holdersWithEnough[0];
    for (let i = 1; i < holdersWithEnough.length; i++) {
      // Use > to ensure tie-break picks the first in input order
      if ((holdersWithEnough[i].headroomEgp ?? 0) > (best.headroomEgp ?? 0)) {
        best = holdersWithEnough[i];
      }
    }
    return { payerId: best.userId, why: "ماسك فلوس البيت وفي ميزانيته" };
  }

  // Rule 4: Else among holdsMoney (any headroom): first in input order
  const anyHolders = adults.filter((c) => c.holdsMoney);
  if (anyHolders.length > 0) {
    return {
      payerId: anyHolders[0].userId,
      why: "ماسك فلوس البيت بس الميزانية مش مكفية",
    };
  }

  // Rule 5: Else if requester is a non-minor candidate
  const requesterIsAdult = adults.find((c) => c.userId === requesterId);
  if (requesterIsAdult) {
    return { payerId: requesterId, why: "مفيش حد ماسك الفلوس" };
  }

  // Rule 6: Else
  return { payerId: null, why: "محتاج حد يدفع" };
}
