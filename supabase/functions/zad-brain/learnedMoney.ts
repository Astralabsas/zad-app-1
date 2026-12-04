// E28 integration step 2: money derived from a notification by the model/bank path is recorded as a
// pending proposal through the door (learned.propose), never as a money row. Only a human tap
// (learned.confirm, source=manual) commits it. This file builds the intent and calls the door;
// it touches no money table.
export interface LearnedMoneyInput {
  userId: string;
  ingestEventId: string | null;
  dedupeHash: string;
  proposalId: string | null;
  txnKind: "expense" | "income" | "transfer";
  amount: number;
  currency: string | null;
  title: string;
  category: string;
  merchant: string | null;
  confidence: number | null;
  /** a known bank/wallet sender => "bank"; the model read it => "model". Never "manual". */
  fromKnownBank: boolean;
}

export interface DoorRpc {
  rpc(fn: string, args: Record<string, unknown>): PromiseLike<{ data: unknown; error: { message: string } | null }>;
}

/** Same guard the door's money.logged applies on confirm: a guessed or odd title would be refused later. */
function cleanTitle(t: string): string {
  const s = t.replace(/[?؟]/g, "").replace(/\s+/g, " ").trim().slice(0, 80);
  return s || "معاملة بنكية";
}

export function buildLearnedMoneyIntent(i: LearnedMoneyInput): Record<string, unknown> {
  const title = cleanTitle(i.title);
  const intentPayload: Record<string, unknown> = {
    amount: Math.round(i.amount * 100) / 100,
    title,
    category: i.category.slice(0, 40),
    txn_kind: i.txnKind,
    wallet: "card",
    ...(i.txnKind === "transfer" ? { transfer_to: "cash" } : {}),
    ...(i.merchant ? { merchant_name: i.merchant.slice(0, 80) } : {}),
    ...(i.currency ? { currency: i.currency } : {}),
  };
  const conf = i.confidence != null && Number.isFinite(i.confidence) ? Math.max(0, Math.min(1, i.confidence)) : undefined;
  return {
    user_id: i.userId,
    kind: "learned.propose",
    // stable per notification: a re-delivered notification replays at the door instead of proposing twice
    client_event_id: `notif_money:${i.dedupeHash.slice(0, 40)}`,
    source: i.fromKnownBank ? "bank" : "model",
    payload: {
      intent_kind: "money.logged",
      intent_payload: intentPayload,
      summary: `${i.txnKind === "income" ? "دخل" : i.txnKind === "transfer" ? "تحويل" : "خصم"} ${intentPayload.amount}${i.currency ? ` ${i.currency}` : ""} — ${title}`.slice(0, 200),
      ...(conf !== undefined ? { confidence: conf } : {}),
      // links the pending row to the confirm card (20261202150000): tapping either place can never write the money twice
      ...(i.proposalId ? { proposal_id: i.proposalId } : {}),
      source_ref: (i.proposalId ? `proposal:${i.proposalId}` : i.ingestEventId ? `ingest:${i.ingestEventId}` : `hash:${i.dedupeHash.slice(0, 24)}`).slice(0, 200),
    },
  };
}

/** Best effort: the confirm card already exists, so a door failure must not drop the notification. */
export async function proposeLearnedMoney(sb: DoorRpc, i: LearnedMoneyInput): Promise<{ ok: boolean; pendingId: string | null; reason?: string }> {
  try {
    const { data, error } = await sb.rpc("zad_commit_intent", { p_intent: buildLearnedMoneyIntent(i) });
    const d = data as { ok?: boolean; row_id?: string | null; reason?: string } | null;
    if (error || d?.ok !== true) return { ok: false, pendingId: null, reason: error?.message ?? d?.reason ?? "refused" };
    return { ok: true, pendingId: d.row_id ?? null };
  } catch (e) {
    return { ok: false, pendingId: null, reason: (e as Error).message };
  }
}
