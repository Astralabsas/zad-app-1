import { assert, assertEquals } from "jsr:@std/assert@1";
import {
  answersQuestion, type OpenQuestion, QUESTION_HEADER, questionBlock, questionTool,
} from "../_shared/openQuestion.ts";
import { runTool } from "./index.ts";
import { freshContext, validateTool } from "./validators.ts";

const q = (dedupe_key: string, extra: Partial<OpenQuestion> = {}): OpenQuestion => ({
  id: "q1", title: "سؤال", body: "نص", about_item: null, created_at: "2026-12-24T00:00:00Z",
  dedupe_key, action_type: "yes_no", ...extra,
});

Deno.test("one question block for both channels", async () => {
  const out = questionBlock(q("x", { about_item: "لبن" }), "٣");
  assert(out.startsWith(QUESTION_HEADER) && out.includes("(بخصوص: لبن)") && out.endsWith("\n\n٣"));
  for (const f of ["../zad-telegram-bot/index.ts", "./index.ts"]) {
    assert((await Deno.readTextFile(new URL(f, import.meta.url))).includes("questionBlock("), f);
  }
});

Deno.test("each server-written key maps to its answer tool, only for the matching detection", () => {
  const snap = {
    cycle_detection: { dedupe_key: "cycle_start_confirm_16" },
    obligation_detection: { dedupe_key: "obligation_confirm_abc" },
  };
  assertEquals(questionTool(q("cash_reconciliation_2026_W52"), snap), "reconcile_cash_balance");
  assertEquals(questionTool(q("cycle_start_confirm_16"), snap), "confirm_cycle_start");
  assertEquals(questionTool(q("cycle_start_confirm_1"), snap), null);
  assertEquals(questionTool(q("obligation_confirm_abc"), snap), "confirm_obligation");
  assertEquals(questionTool(q("obligation_confirm_bnpl_zz"), snap), null);
  assertEquals(questionTool(q("uncategorized_spend_2026-12-24"), snap), "set_transaction_category");
  assertEquals(questionTool(q("notif_ambiguous_1"), snap), "log_transaction");
  assertEquals(questionTool(q("milk_left", { about_item: "لبن", action_type: "number" }), snap), "update_inventory_qty");
  assertEquals(questionTool(q("something_else"), snap), null);
  const stock = q("milk_left", { about_item: "لبن", action_type: "number" });
  assert(answersQuestion(stock, "update_inventory_qty", { item_name: "لبن" }, "update_inventory_qty"));
  assert(!answersQuestion(stock, "update_inventory_qty", { item_name: "رز" }, "update_inventory_qty"));
  assert(!answersQuestion(q("notif_ambiguous_1"), "log_transaction", {}, "log_transaction"));
});

Deno.test("the question is acted only after the tool wrote", async () => {
  const updates: unknown[] = [];
  // Every query succeeds with `rows`; only the zad_insights update is recorded.
  const sb = (cash: number) => {
    const chain = (table: string): unknown =>
      new Proxy({}, {
        get: (_t, p) => {
          if (p === "then") return (r: (v: unknown) => void) => r({ data: null, error: null });
          if (p === "update") {
            return (row: unknown) => {
              if (table === "zad_insights") updates.push(row);
              return chain(table);
            };
          }
          return () => chain(table);
        },
      });
    return { from: chain, rpc: () => Promise.resolve({ data: cash, error: null }) } as never;
  };
  const input = { reported_amount: 100, insight_id: "q1" };
  const scope = { source: "confirm", runId: null, eventKey: "k" } as never;
  // The door returns nothing here, so the write is refused.
  await runTool(sb(0), "u", "reconcile_cash_balance", input, {}, freshContext("u"), scope);
  assertEquals(updates.length, 0);
  const ok = {
    from: (sb(0) as { from: (t: string) => unknown }).from,
    rpc: (fn: string) =>
      Promise.resolve({ data: fn === "zad_cash_balance" ? 0 : { ok: true, row_id: "t1" }, error: null }),
  } as never;
  await runTool(ok, "u", "reconcile_cash_balance", input, {}, freshContext("u"), scope);
  assertEquals(updates.map((u) => (u as { status?: string }).status), ["acted"]);
});

Deno.test("a child account is refused every answer tool that touches money or the cycle", async () => {
  const snap = { family: { mine: { role: "child" } } };
  for (const t of ["reconcile_cash_balance", "confirm_cycle_start", "confirm_obligation", "set_transaction_category"]) {
    assertEquals((await validateTool(t, {}, snap, freshContext("u"))).ok, false, t);
  }
});
