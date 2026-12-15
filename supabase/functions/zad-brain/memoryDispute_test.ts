// 3.4: «مش صح» ⇒ الحقيقة في الرد اللي فات تتسحب من الباب، ومابترجعش (شاهد القبر في upsert، تنفيذه الفعلي في sql/tests/memory_dispute_test.sql).
import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { disputeAskBlock, disputeBlock, disputeMemoryFact, factUsedInReply, isMemoryDispute } from "./memoryDispute.ts";

const notes = [
  { id: "n1", scope: "diet", note: "مابياكلش سمك" },
  { id: "n2", scope: "work", note: "بيشتغل في بنك" },
  { id: "n3", scope: "pet", note: "عنده قطة اسمها لولو", shared_by: "ماما" },
];

Deno.test("dispute: short objections count, long messages and plain agreement do not", () => {
  for (const m of ["مش صح", "غلط!", "لا مش كده", "لأ مش كده", "ده غلط", "مش صحيح."]) assert(isMemoryDispute(m), m);
  for (const m of ["صح", "تمام", "سجل ٥٠٠ بنزين", "الفاتورة غلط في الحساب وعايزك تراجع السعر اللي كتبته امبارح وتقولي ايه الفرق"]) assert(!isMemoryDispute(m), m);
});

Deno.test("dispute: the fact the last reply used is found; ties, other people's notes and no overlap give nothing", () => {
  assertEquals(factUsedInReply("ما اقترحتش سمك عشان كده", notes)?.id, "n1");
  assertEquals(factUsedInReply("وانت بتشتغل في بنك فالمواعيد صباحي", notes)?.id, "n2");
  assertEquals(factUsedInReply("عندك قطة اسمها لولو", notes), null); // shared_by: not his to retire from here
  assertEquals(factUsedInReply("الجو حلو النهارده", notes), null);
  assertEquals(factUsedInReply("سمك وبنك", [{ id: "a", note: "سمك طازة" }, { id: "b", note: "سمك مشوي" }]), null);
});

Deno.test("dispute: a thin overlap (one word out of many in the fact) retires nothing", () => {
  const long = [{ id: "L", note: "بيشتغل مهندس برمجيات في شركة كبيرة بالقاهرة" }];
  assertEquals(factUsedInReply("الشركة دي حلوة", long), null);
  assertEquals(factUsedInReply("بما إنك مهندس برمجيات", long)?.id, "L");
  assertStringIncludes(disputeAskBlock(), "ماتمسحش");
});

Deno.test("dispute: the correction goes through the one door as memory.fact_disputed with only the fact id", async () => {
  const calls: Array<{ fn: string; args: { p_intent: Record<string, unknown> } }> = [];
  const sb = { rpc: (fn: string, args: { p_intent: Record<string, unknown> }) => { calls.push({ fn, args }); return Promise.resolve({ data: { ok: true, row_id: "n1", payload: {} }, error: null }); } };
  // deno-lint-ignore no-explicit-any
  const ok = await disputeMemoryFact(sb as any, "u1", { source: "telegram", runId: null }, notes[0]);
  assert(ok);
  assertEquals(calls.length, 1);
  assertEquals(calls[0].fn, "zad_commit_intent");
  assertEquals(calls[0].args.p_intent.kind, "memory.fact_disputed");
  assertEquals(calls[0].args.p_intent.payload, { id: "n1" });
  // the door refusing (fact already gone) is not a success
  const gone = { rpc: () => Promise.resolve({ data: { ok: false, reason: "fact_not_found" }, error: null }) };
  // deno-lint-ignore no-explicit-any
  assertEquals(await disputeMemoryFact(gone as any, "u1", { source: "app_chat", runId: null }, notes[0]), false);
  assertStringIncludes(disputeBlock(notes[0].note), "مابياكلش سمك");
});

const sql = await Deno.readTextFile(new URL("../../migrations/20261232170000_memory_dispute_tombstone.sql", import.meta.url));
const exec = await Deno.readTextFile(new URL("./execInsightsMemory.ts", import.meta.url));
const index = await Deno.readTextFile(new URL("./index.ts", import.meta.url));

Deno.test("dispute: the retired fact leaves this turn's context, and upsert / resolve_conflict / replace_single honour tombstone and frozen", async () => {
  assertStringIncludes(index, "snap.memory = (snap.memory ?? []).filter((m: { id: string }) => m.id !== fact.id);");
  assertStringIncludes(index, "relevantMemory = relevantMemory.filter((m: { id: string }) => m.id !== fact.id);");
  assertStringIncludes(sql, "return ''retired''");
  assertStringIncludes(sql, "''reason'', ''frozen''");
  assertStringIncludes(sql, "return v_id;");
  // the user restating a retired fact clears the tombstone and saves; the model's own extraction never passes explicit
  assertStringIncludes(sql, "zad_memory_tombstone_clear");
  assertStringIncludes(index, '(time.explicit || time.confirmed)');
  assertStringIncludes(exec, "explicit: !!ctx.heard");
  assert(!/explicit/.test(await Deno.readTextFile(new URL("./consolidation.ts", import.meta.url))), "nightly extraction is never explicit");
  assert(!/grant (insert|update|delete)[^;]*zad_memory_tombstone[^;]*authenticated/.test(sql), "clients cannot write tombstones");
});
