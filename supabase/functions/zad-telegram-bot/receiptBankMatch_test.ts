import { assertEquals } from "jsr:@std/assert@1";
import {
  type BankMatch, linkKeyboard, packUuid, parseBankCandidates, parseLinkCallback, parseSeparateCallback, pickLinkCandidate,
  unpackUuid,
} from "./receiptBankMatch.ts";

const paid = new Date("2026-10-08T18:00:00Z");
const cand = (over: Record<string, unknown> = {}) => ({
  id: "a", kind: "transaction", txn_kind: "expense", transfer_to: null, amount: 100, merchant: "كازيون",
  at: paid.toISOString(), suggested: "link", ...over,
});

Deno.test("the server's candidates become matches, in the server's order", () => {
  const m = parseBankCandidates([cand({ id: "near" }), cand({ id: "far", kind: "proposal", merchant: "كارفور" })]);
  assertEquals(m.map((c) => [c.id, c.kind, c.merchant]), [["near", "transaction", "كازيون"], ["far", "proposal", "كارفور"]]);
  assertEquals(m[0].at.getTime(), paid.getTime());
});

Deno.test("an unreadable answer is no match, never an error", () => {
  assertEquals(parseBankCandidates(null), []);
  assertEquals(parseBankCandidates({ error: "x" }), []);
  assertEquals(parseBankCandidates([null, "x", cand({ kind: "other" }), cand({ at: "nope" }), cand({ amount: "abc" }), cand({ id: 5 })]), []);
});

Deno.test("an InstaPay transfer and a cash withdrawal are candidates the bot can now see", () => {
  const m = parseBankCandidates([
    cand({ id: "insta", txn_kind: "transfer", transfer_to: "bank" }),
    cand({ id: "atm", txn_kind: "transfer", transfer_to: "cash", suggested: "treat_as_withdrawal" }),
  ]);
  assertEquals(m.map((c) => [c.id, c.txnKind, c.suggested]), [["insta", "transfer", "link"], ["atm", "transfer", "treat_as_withdrawal"]]);
});

Deno.test("the bot asks about the first candidate the server says to link; a withdrawal is not linked", () => {
  const m = parseBankCandidates([
    cand({ id: "atm", txn_kind: "transfer", transfer_to: "cash", suggested: "treat_as_withdrawal" }),
    cand({ id: "card" }),
  ]);
  assertEquals(pickLinkCandidate(m)?.id, "card");
  assertEquals(pickLinkCandidate(parseBankCandidates([cand({ id: "atm", suggested: "treat_as_withdrawal" })])), null);
  assertEquals(pickLinkCandidate([]), null);
});

Deno.test("an unknown suggestion falls back to link, as the server's default", () => {
  assertEquals(parseBankCandidates([cand({ suggested: "weird" })])[0].suggested, "link");
});

Deno.test("uuid pack round-trips and callback_data stays under 64 bytes", () => {
  const a = "11111111-2222-3333-4444-555555555555";
  const b = "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee";
  assertEquals(unpackUuid(packUuid(a)), a);
  const match: BankMatch = { kind: "proposal", id: b, amount: 1, merchant: "x", at: paid, txnKind: "expense", suggested: "link" };
  const kb = linkKeyboard(a, match);
  for (const btn of kb.flat()) assertEquals(new TextEncoder().encode(btn.callback_data).length <= 64, true);
  assertEquals(parseLinkCallback(kb[0][0].callback_data), { pendingId: a, targetKind: "proposal", targetId: b });
  assertEquals(parseSeparateCallback(kb[0][1].callback_data), a);
  assertEquals(parseLinkCallback("pk:x:pbad"), null);
});
