import { assertEquals } from "jsr:@std/assert@1";
import { learnedLines } from "./learned.ts";
import { staffDecisionReviews } from "./staff.ts";

const NOW = Date.parse("2026-12-21T00:00:00Z");
const old = new Date(NOW - 40 * 86_400_000).toISOString();

Deno.test("learned: a day_plan decision, finished or not, teaches no money lesson", () => {
  const plans = ["done_all", "done_part", "changed"].flatMap((result) =>
    Array(3).fill({ kind: "day_plan", result, decided_at: old })
  );
  assertEquals(learnedLines([], plans, NOW), []);
});

Deno.test("money decision review leaves day_plan rows alone", async () => {
  const rows = [
    { id: "plan", kind: "day_plan", decided_at: old, reviews: 0, label: "خطة يوم", one_time_cost: 0, monthly_cost: 0, monthly_income_change: 0, baseline_income: 0, baseline_spend: 0, baseline_days: 0 },
    { id: "money", kind: null, decided_at: old, reviews: 0, label: "غسالة", one_time_cost: 100, monthly_cost: 0, monthly_income_change: 0, baseline_income: 0, baseline_spend: 0, baseline_days: 0 },
  ];
  const marked: string[] = [];
  const sb = {
    from: (table: string) => {
      let list: Array<Record<string, unknown>> = table === "zad_decision_log" ? rows : [];
      const b: Record<string, unknown> = {};
      for (const m of ["select", "eq", "lt", "lte", "gte", "order", "limit"]) b[m] = () => b;
      // Same meaning as the PostgREST filter the code sends.
      b.or = (expr: string) => (list = expr === "kind.is.null,kind.neq.day_plan" ? list.filter((r) => r.kind !== "day_plan") : list, b);
      b.update = () => ({ eq: (_c: string, id: string) => ({ eq: () => (marked.push(id), Promise.resolve({ error: null })) }) });
      b.then = (ok: (v: unknown) => unknown) => Promise.resolve({ data: list, error: null }).then(ok);
      return b;
    },
    // deno-lint-ignore no-explicit-any
  } as any;
  const r = await staffDecisionReviews(sb, "u", new Date(NOW));
  await r.commit();
  assertEquals(marked, ["money"]);
});
