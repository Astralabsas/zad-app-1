import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { learnedLines, loadLearnedLines } from "./learned.ts";
import { dealSureLine } from "./tasteDeals.ts";
import { sharedFactLines } from "../_shared/sharedFactLines.ts";

const NOW = Date.parse("2026-12-21T00:00:00Z");
const day = (n: number) => new Date(NOW - n * 86_400_000).toISOString();

Deno.test("learned: errands, reminders and decisions tally into at most 3 lessons", () => {
  const errands = Array(4).fill(0).map((_, i) => ({ handoff_kind: "errand", status: "done", created_at: day(10 + i), done_at: day(9 + i) }));
  const reminders = Array(3).fill(0).map((_, i) => ({ handoff_kind: "reminder", status: "expired", created_at: day(20 + i) }));
  const decisions = Array(3).fill(0).map((_, i) => ({ kind: "gold", result: "lost", decided_at: day(30 + i) }));
  const lines = learnedLines([...errands, ...reminders], decisions, NOW);
  assertEquals(lines.length, 3);
  assertStringIncludes(lines.join("\n"), "المشاوير");
  assertStringIncludes(lines.join("\n"), "الدهب");
  assertEquals(learnedLines([{ handoff_kind: "errand", status: "done", created_at: day(1) }], [], NOW), []);
  assertEquals(learnedLines([{ handoff_kind: "errand", status: "done", created_at: day(400) }], [], NOW), []);
});

Deno.test("learned: agreeing without doing teaches nothing", () => {
  const agreed = Array(4).fill({ handoff_kind: "errand", status: "done", created_at: day(5), done_at: null });
  assertEquals(learnedLines(agreed, [], NOW), []);
});

Deno.test("learned: a failing read gives no lessons", async () => {
  const sb = { from: () => { throw new Error("down"); } } as unknown as SupabaseClient;
  assertEquals(await loadLearnedLines(sb, "u", NOW), []);
});

Deno.test("learned: the loader reads handoffs as requester or runner and maps rows", async () => {
  const seen: string[] = [];
  const q = (rows: unknown[], table: string) => {
    const c: Record<string, unknown> = {};
    for (const m of ["select", "gte", "not", "eq", "limit"]) c[m] = () => c;
    c.or = (f: string) => { seen.push(`${table}:${f}`); return c; };
    c.then = (r: (v: unknown) => unknown) => r({ data: rows, error: null });
    return c;
  };
  const rows = Array(3).fill({ handoff_kind: "errand", status: "done", created_at: day(5), done_at: day(4) });
  const sb = { from: (t: string) => q(t === "zad_agent_handoffs" ? rows : [], t) } as unknown as SupabaseClient;
  const lines = await loadLearnedLines(sb, "u1", NOW);
  assertEquals(lines.length, 1);
  assertStringIncludes(seen[0], "from_user_id.eq.u1,to_user_id.eq.u1");
});

Deno.test("family facts render through sharedFactLines: deduped, attributed", () => {
  const lines = sharedFactLines([
    { note: "بيحب الشاي", shared_by: "بابا", evidence_count: 1 },
    { note: "بيحب  الشاي", shared_by: "ماما", evidence_count: 3 },
  ]);
  assertEquals(lines, ["- بيحب  الشاي (من ماما)"]);
});

Deno.test("confidence: a deal from a stated like carries متأكد with its source; no like, no line", () => {
  const rows = [{ note: "بيحب: قهوة", evidence_count: 4, last_seen: day(2) }];
  const line = dealSureLine({ item: "قهوة تركي", store: "كارفور" }, rows, NOW);
  assertEquals(line, "متأكد · المصدر: قلتلي إنك بتحب ده");
  assertEquals(dealSureLine({ item: "قهوة", store: "x" }, [{ note: "بيحب: قهوة", evidence_count: 1, last_seen: day(200) }], NOW), "مش متأكد · المصدر: قلتلي إنك بتحب ده");
  assertEquals(dealSureLine({ item: "زيت", store: "x" }, rows, NOW), null);
  assertEquals(dealSureLine({ item: "قهوة", store: "x" }, [{ note: "مش بيحب: قهوة", evidence_count: 5, last_seen: day(1) }], NOW), null);
});

Deno.test("learned: a finished day plan shows as one line from its row, and a plan with no result shows nothing", () => {
  const row = { kind: "day_plan", result: "done_part", result_value: "75", decided_at: day(3), result_at: day(1) };
  const lines = learnedLines([], [row], NOW);
  assertEquals(lines.length, 1);
  assertStringIncludes(lines[0], "اتعمل جزء منها");
  assertStringIncludes(lines[0], "75");
  assertEquals(learnedLines([], [{ ...row, result: null, result_value: null }], NOW), []);
});
