// قرار المالك: شرا واحد = صف فلوس واحد ودخول مخزن واحد، وبعد كل صرف كاش «فاضل كام».
import { assert, assertEquals } from "jsr:@std/assert@1";
import { cashLeftNote } from "./cashLeft.ts";
import { rowToRestock, tickQuantity } from "./tickRestock.ts";
import { linkQuestion } from "../zad-telegram-bot/receiptBankMatch.ts";

Deno.test("a bot tick tops up the same row, else the fullest of the same product", () => {
  const rows = [
    { id: "a", item_name: "ماء إيلان", quantity: 2 },
    { id: "b", item_name: "ماء بونا", quantity: 5 },
    { id: "c", item_name: "عيش", quantity: 1 },
  ];
  assertEquals(rowToRestock(rows, "عيش")?.id, "c");
  assertEquals(rowToRestock(rows, "مياه")?.id, "b");
  assertEquals(rowToRestock(rows, "شاي"), null, "never in the pantry: the line stays a line");
  assertEquals([tickQuantity(3), tickQuantity(null), tickQuantity(0)], [3, 1, 1]);
});

Deno.test("cash left: the door's figure, else the ledger, else nothing", async () => {
  // deno-lint-ignore no-explicit-any
  const sb = (data: unknown, error: unknown = null) => ({ rpc: () => Promise.resolve({ data, error }) }) as any;
  assert((await cashLeftNote(sb(999), "u", 450.5)).includes("450.5"));
  assert((await cashLeftNote(sb(120), "u")).includes("120"));
  assertEquals(await cashLeftNote(sb(null), "u"), "");
  assertEquals(await cashLeftNote(sb(null, { message: "down" }), "u"), "");
});

Deno.test("an older charge is asked about with its day", () => {
  const match = { kind: "transaction" as const, id: "x", amount: 90, merchant: "كازيون", at: new Date("2026-12-01T10:00:00Z"), txnKind: "expense", suggested: "link" as const };
  assert(linkQuestion(match, "90", new Date("2026-12-03T12:00:00Z")).includes("يوم 1/12"));
  assert(!linkQuestion(match, "90", new Date("2026-12-01T12:00:00Z")).includes("يوم"));
});
