import { assert, assertEquals } from "jsr:@std/assert@1";
import { buildLearnedMoneyIntent, proposeLearnedMoney, type LearnedMoneyInput } from "./learnedMoney.ts";

const base: LearnedMoneyInput = {
  userId: "u1", ingestEventId: "e1", dedupeHash: "a".repeat(64), proposalId: "p1", txnKind: "expense",
  amount: 350.5, currency: "EGP", title: "كارفور؟", category: "أخرى", merchant: "Carrefour", confidence: 0.9, fromKnownBank: false,
};

/** Fake door: records every rpc and every table touch; models learned.propose as a pending insert only. */
function fakeDoor() {
  const rpcs: Array<{ fn: string; intent: Record<string, any> }> = [];
  const moneyRows: unknown[] = [];
  const pending: unknown[] = [];
  const committed: unknown[] = [];
  const sb = {
    rpc(fn: string, args: Record<string, unknown>): Promise<{ data: any; error: null }> {
      const intent = args.p_intent as Record<string, any>;
      rpcs.push({ fn, intent });
      if (intent.kind === "learned.propose") {
        pending.push(intent.payload);
        return Promise.resolve({ data: { ok: true, row_id: "pend1" }, error: null });
      }
      // learned.confirm: only a human (source manual) may commit, mirroring the SQL.
      if (intent.kind === "learned.confirm") {
        if (intent.source !== "manual") return Promise.resolve({ data: { ok: false, reason: "needs_human" }, error: null });
        moneyRows.push(pending[0]); committed.push(intent);
        return Promise.resolve({ data: { ok: true }, error: null });
      }
      return Promise.resolve({ data: { ok: false, reason: "unknown_kind" }, error: null });
    },
  };
  return { sb, rpcs, moneyRows, pending };
}

Deno.test("model-classified money becomes a pending proposal and writes no money row", async () => {
  const d = fakeDoor();
  const r = await proposeLearnedMoney(d.sb, base);
  assertEquals(r, { ok: true, pendingId: "pend1" });
  assertEquals(d.rpcs.length, 1);
  assertEquals(d.rpcs[0].intent.kind, "learned.propose");
  assertEquals(d.rpcs[0].intent.source, "model");
  assertEquals(d.rpcs[0].intent.payload.intent_kind, "money.logged");
  assertEquals(d.pending.length, 1);
  assertEquals(d.moneyRows.length, 0);
});

Deno.test("a known bank sender is recorded as source bank, never manual", () => {
  assertEquals(buildLearnedMoneyIntent({ ...base, fromKnownBank: true }).source, "bank");
  assertEquals(buildLearnedMoneyIntent(base).source, "model");
});

Deno.test("only a manual confirm commits; model/bank/cron confirm is refused", async () => {
  const d = fakeDoor();
  await proposeLearnedMoney(d.sb, base);
  for (const source of ["model", "bank", "cron"]) {
    const r = await d.sb.rpc("zad_commit_intent", { p_intent: { kind: "learned.confirm", source, payload: { pending_id: "pend1" } } });
    assertEquals((await r).data, { ok: false, reason: "needs_human" });
  }
  assertEquals(d.moneyRows.length, 0);
  await d.sb.rpc("zad_commit_intent", { p_intent: { kind: "learned.confirm", source: "manual", payload: { pending_id: "pend1" } } });
  assertEquals(d.moneyRows.length, 1);
});

Deno.test("intent is deduped by a stable key, titles are sanitised, transfers get transfer_to", () => {
  const a = buildLearnedMoneyIntent(base);
  assertEquals(a.client_event_id, buildLearnedMoneyIntent({ ...base }).client_event_id);
  const p = (a.payload as any).intent_payload;
  assert(!/[?؟]/.test(p.title));
  assertEquals(p.amount, 350.5);
  assertEquals((buildLearnedMoneyIntent({ ...base, txnKind: "transfer" }).payload as any).intent_payload.transfer_to, "cash");
  assertEquals((a.payload as any).source_ref, "proposal:p1");
});

Deno.test("a door failure never throws (the confirm card still stands)", async () => {
  const r = await proposeLearnedMoney({ rpc: () => Promise.reject(new Error("boom")) }, base);
  assertEquals(r.ok, false);
  const r2 = await proposeLearnedMoney({ rpc: () => Promise.resolve({ data: { ok: false, reason: "not_money_kind" }, error: null }) }, base);
  assertEquals(r2.reason, "not_money_kind");
});

Deno.test("the intent carries proposal_id so the door links the pending row to the confirm card", () => {
  assertEquals((buildLearnedMoneyIntent(base).payload as any).proposal_id, "p1");
  assertEquals((buildLearnedMoneyIntent({ ...base, proposalId: null }).payload as any).proposal_id, undefined);
});
