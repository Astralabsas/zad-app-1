// «تم» على ميعاد متكرر: القاعدة بترجّع الصف 'upcoming' (20261203010000)، والرد مايقولش إن الميعاد خلص.
import { assert, assertStringIncludes } from "jsr:@std/assert@1";
import { runTool } from "./index.ts";
import { freshContext } from "./validators.ts";

const ID = "00000000-0000-0000-0000-0000000000bb";

function fakeSb(row: Record<string, unknown>, after: Record<string, unknown>) {
  const b: Record<string, unknown> = {};
  for (const m of ["select", "eq", "or", "limit", "gte", "lte", "order", "upsert", "in", "is", "insert", "maybeSingle"]) b[m] = () => b;
  b.then = (ok: (v: unknown) => unknown) => ok({ data: row, error: null });
  return {
    from: () => b,
    rpc: () => Promise.resolve({ data: { ok: true, duplicate: false, row_id: ID, payload: { after } }, error: null }),
  };
}

const run = (row: Record<string, unknown>, after: Record<string, unknown>, input: Record<string, unknown>) =>
  // deno-lint-ignore no-explicit-any
  runTool(fakeSb(row, after) as any, "u", "update_appointment", { appointment_id: ID, ...input }, {}, freshContext("u"), { source: "app_chat", runId: null });

const weekly = { id: ID, title: "جلسة العلاج", starts_at: "2026-12-10T09:00:00Z", status: "upcoming", recurrence: "weekly" };

Deno.test("done on a recurring appointment says this time was confirmed and the series goes on", async () => {
  const r = await run(weekly, weekly, { status: "done" });
  assertStringIncludes(r, "المرة دي من ميعاد «جلسة العلاج»");
  assertStringIncludes(r, "لسه مستمر");
  assert(!r.includes("تم تعديل الميعاد") && !r.includes("التعديلات"), r);

  const both = await run(weekly, { ...weekly, title: "جلسة" }, { status: "done", title: "جلسة" });
  assertStringIncludes(both, "وباقي التعديلات اتطبقت");
});

Deno.test("done on a one-time appointment and cancel keep the old reply", async () => {
  const once = { ...weekly, recurrence: "once" };
  assertStringIncludes(await run(once, { ...once, status: "done" }, { status: "done" }), "تم تعديل الميعاد");
  assertStringIncludes(await run(weekly, { ...weekly, status: "cancelled" }, { status: "cancelled" }), "تم تعديل الميعاد");
});
