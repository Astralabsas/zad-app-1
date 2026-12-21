export interface OpsAction {
  kind: "purchase" | "errand" | "occasion_task" | "reminder";
  amountEgp?: number;
  forUserId: string;
  byUserId: string;
  payerId?: string;
}

export interface OpsPolicy {
  autoLimitEgp: number;
  approverIds: string[];
}

export type Gate = { ok: true } | { ok: false; approverIds: string[]; why: string };

/**
 * Determines if an automated household action needs human approval based on a set of rules.
 * Rules are applied in order, and the first match wins.
 */
export function opsApproval(a: OpsAction, p: OpsPolicy): Gate {
  const filter = (ids: string[]) => {
    const unique = Array.from(new Set(ids));
    return unique.filter((id) => id !== a.byUserId);
  };

  // 1. reminder for oneself (forUserId === byUserId) -> ok.
  if (a.kind === "reminder" && a.forUserId === a.byUserId) {
    return { ok: true };
  }

  // 2. amountEgp is NaN or negative -> {ok:false, approverIds: p.approverIds minus byUserId, why:"المبلغ مش واضح"}.
  if (a.amountEgp !== undefined && (Number.isNaN(a.amountEgp) || a.amountEgp < 0)) {
    return {
      ok: false,
      approverIds: filter(p.approverIds),
      why: "المبلغ مش واضح",
    };
  }

  // 3. purchase with amountEgp > autoLimitEgp -> not ok, approvers = (payerId ? [payerId] : approverIds) minus byUserId;
  // if that leaves none, approvers = approverIds minus byUserId; why = "فوق حد الصرف التلقائي".
  if (a.kind === "purchase" && a.amountEgp !== undefined && a.amountEgp > p.autoLimitEgp) {
    let approvers = filter(a.payerId ? [a.payerId] : p.approverIds);
    if (approvers.length === 0) {
      approvers = filter(p.approverIds);
    }
    return {
      ok: false,
      approverIds: approvers,
      why: "فوق حد الصرف التلقائي",
    };
  }

  // 4. forUserId !== byUserId and kind is errand or occasion_task -> not ok, approvers [forUserId], why "لازم صاحبه يوافق".
  if (a.forUserId !== a.byUserId && (a.kind === "errand" || a.kind === "occasion_task")) {
    return {
      ok: false,
      approverIds: filter([a.forUserId]),
      why: "لازم صاحبه يوافق",
    };
  }

  // 5. otherwise ok.
  return { ok: true };
}
