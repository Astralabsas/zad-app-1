import { assert, assertEquals } from "jsr:@std/assert@1";
import { CHAT_TOOLS, executeTool, runTool } from "./index.ts";
import { LOG_GLUCOSE_TOOL_NAME, normalizeGlucoseUnit, normalizeMealContext, validateLogGlucoseReading } from "./glucoseTool.ts";
import { intentToolHints, scopeToolsForSpecialist, SPECIALIST_TOOL_SCOPE } from "./specialists.ts";
import { CHILD_BLOCKED_TOOLS, freshContext, MUTATING_TOOLS, validateTool } from "./validators.ts";

const ADULT = "11111111-1111-1111-1111-111111111111";
const OTHER = "22222222-2222-2222-2222-222222222222";
const CHILD = "33333333-3333-3333-3333-333333333333";
const SCOPE = { source: "app_chat" as const, runId: "run-g1" };

Deno.test("5.12: log_glucose_reading is registered, scoped to pharmacy, child-blocked, and mutating", () => {
  assert(CHAT_TOOLS.some((t) => t.name === LOG_GLUCOSE_TOOL_NAME));
  assert(MUTATING_TOOLS.includes(LOG_GLUCOSE_TOOL_NAME));
  assert(CHILD_BLOCKED_TOOLS.includes(LOG_GLUCOSE_TOOL_NAME));
  assert(SPECIALIST_TOOL_SCOPE.pharmacy.includes(LOG_GLUCOSE_TOOL_NAME));

  assertEquals(intentToolHints("قست السكر وطلع ١٤٠ بعد الأكل").includes(LOG_GLUCOSE_TOOL_NAME), true);
  assertEquals(intentToolHints("سجلي قراءة السكر 6.2 mmol/l صايم").includes(LOG_GLUCOSE_TOOL_NAME), true);
  // «سكر ٢ كيلو» في البقالة مابيجيبش أداة السكر الطبية
  assertEquals(intentToolHints("ضيف سكر ٢ كيلو في قايمة المشتريات").includes(LOG_GLUCOSE_TOOL_NAME), false);

  const pharmacyTools = scopeToolsForSpecialist(CHAT_TOOLS, "pharmacy", null, []).map((t) => t.name);
  assert(pharmacyTools.includes(LOG_GLUCOSE_TOOL_NAME));
});

Deno.test("5.12: pure validator enforces bounds, meal context, child restrictions, self-only boundary, and no dose/diagnosis", async () => {
  assertEquals(normalizeGlucoseUnit("mg/dL"), "mg_dl");
  assertEquals(normalizeGlucoseUnit("mmol/L"), "mmol_l");
  assertEquals(normalizeGlucoseUnit("unknown"), null);

  assertEquals(normalizeMealContext("صايم"), "fasting");
  assertEquals(normalizeMealContext("بعد الأكل"), "after_meal");
  assertEquals(normalizeMealContext("قبل النوم"), "bedtime");
  assertEquals(normalizeMealContext("bad_ctx"), null);

  const ctx = freshContext(ADULT);
  assertEquals(validateLogGlucoseReading({ value: 120, unit: "mg_dl", meal_context: "fasting" }, {}, ctx).ok, true);
  assertEquals(validateLogGlucoseReading({ value: 0, unit: "mg_dl" }, {}, ctx).ok, false);
  assertEquals(validateLogGlucoseReading({ value: -10, unit: "mg_dl" }, {}, ctx).ok, false);
  assertEquals(validateLogGlucoseReading({ value: 1600, unit: "mg_dl" }, {}, ctx).ok, false);
  assertEquals(validateLogGlucoseReading({ value: 90, unit: "mmol_l" }, {}, ctx).ok, false);
  assertEquals(validateLogGlucoseReading({ value: 15 }, {}, ctx).ok, false); // unit required for low ambiguous value
  assertEquals(validateLogGlucoseReading({ value: 120, unit: "mg_dl", meal_context: "invalid" }, {}, ctx).ok, false);
  assertEquals(validateLogGlucoseReading({ value: 120, unit: "mg_dl", measured_at: "2099-01-01T00:00:00Z" }, {}, ctx).ok, false);
  assertEquals(validateLogGlucoseReading({ value: 120, unit: "mg_dl", note: "زود الأنسولين 10 وحدات" }, {}, ctx).ok, false);

  // Self-only boundary
  assertEquals(validateLogGlucoseReading({ value: 120, unit: "mg_dl", for_person: "ماما" }, {}, ctx).ok, false);
  assertEquals(validateLogGlucoseReading({ value: 120, unit: "mg_dl", for_user: OTHER }, {}, ctx).ok, false);
  assertEquals(validateLogGlucoseReading({ value: 120, unit: "mg_dl", for_person: "أنا" }, {}, ctx).ok, true);

  // Child account blocked via validateTool
  const vChild = await validateTool(
    LOG_GLUCOSE_TOOL_NAME,
    { value: 120, unit: "mg_dl" },
    { family: { mine: { role: "child" } } },
    freshContext(CHILD),
  );
  assertEquals(vChild.ok, false);
});

Deno.test("5.12: executor commits through zad_commit_intent (health.reading_added), obeys glucoseGuard, and logs zero health values", async () => {
  const rpcCalls: Array<{ fn: string; args: Record<string, unknown> }> = [];
  const insertedActions: Array<Record<string, unknown>> = [];
  const insertedGuards: Array<Record<string, unknown>> = [];

  const sb = {
    rpc: (fn: string, args: Record<string, unknown>) => {
      rpcCalls.push({ fn, args });
      if (fn === "zad_is_minor_user") {
        return Promise.resolve({ data: args.p_who === CHILD, error: null });
      }
      if (fn === "zad_commit_intent") {
        return Promise.resolve({
          data: { ok: true, duplicate: false, row_id: "r-123", payload: { row_id: "r-123" } },
          error: null,
        });
      }
      return Promise.resolve({ data: null, error: null });
    },
    from: (table: string) => ({
      insert: (row: Record<string, unknown>) => {
        if (table === "agent_actions") insertedActions.push(row);
        if (table === "zad_guard_events") insertedGuards.push(row);
        return Promise.resolve({ data: [row], error: null });
      },
    }),
  };

  const ctx = freshContext(ADULT);
  ctx.said = "قست السكر 135 بعد الأكل";
  // deno-lint-ignore no-explicit-any
  const out = await executeTool(sb as any, ADULT, LOG_GLUCOSE_TOOL_NAME, {
    value: 135,
    unit: "mg_dl",
    meal_context: "after_meal",
    note: "بعد الغدا",
  }, {}, ctx, SCOPE);

  assert(out.includes("اتسجلت قراءة السكر"));
  assert(out.includes("135"));
  assert(out.includes("بعد الأكل"));
  // Strictly never suggests insulin/dose or diagnosis
  assert(!/انسولين|أنسولين|جرع|وحدات|تشخيص|مصاب/i.test(out));

  const commit = rpcCalls.find((c) => c.fn === "zad_commit_intent");
  assert(commit !== undefined);
  const intent = commit.args.p_intent as Record<string, unknown>;
  assertEquals(intent.kind, "health.reading_added");
  assertEquals(intent.user_id, ADULT);
  const payload = intent.payload as Record<string, unknown>;
  assertEquals(payload.value, 135);
  assertEquals(payload.unit, "mg_dl");
  assertEquals(payload.context, "after_meal");
  assertEquals(payload.source, "manual");

  // Privacy: no glucose numeric value or note persisted in agent_actions or ctx.mutations
  assertEquals(insertedActions.length, 1);
  // The random ids are left out: a UUID contains "135" by chance now and then.
  const { id: _id, trace_id: _trace, ...action } = insertedActions[0];
  const actionJson = JSON.stringify(action);
  assert(!actionJson.includes("135"), "health value must not be logged in agent_actions");
  assert(!actionJson.includes("بعد الغدا"), "health note must not be logged in agent_actions");
  assert(!JSON.stringify(ctx.mutations).includes("135"), "health value must not be in ctx.mutations");

  // Child account rejected even when snapshot does not indicate child (via zad_is_minor_user)
  // deno-lint-ignore no-explicit-any
  const kidOut = await executeTool(sb as any, CHILD, LOG_GLUCOSE_TOOL_NAME, {
    value: 110,
    unit: "mg_dl",
  }, {}, freshContext(CHILD), SCOPE);
  assert(kidOut.startsWith("مرفوض:"));

  // Validator rejection via runTool never leaks health value into zad_guard_events
  // deno-lint-ignore no-explicit-any
  const rejectedOut = await runTool(sb as any, ADULT, LOG_GLUCOSE_TOOL_NAME, {
    value: 120,
    unit: "mg_dl",
    for_person: "ماما",
  }, {}, freshContext(ADULT), SCOPE);
  assert(rejectedOut.startsWith("مرفوض:"));
  assertEquals(insertedGuards.length, 1);
  assert(!JSON.stringify(insertedGuards[0]).includes("120"), "health value must not leak into zad_guard_events");
});

Deno.test("5.12: maps glucose door refusals cleanly", async () => {
  const doorErr = (reason: string) => ({
    rpc: (fn: string) => {
      if (fn === "zad_is_minor_user") return Promise.resolve({ data: false, error: null });
      if (fn === "zad_commit_intent") return Promise.resolve({ data: { ok: false, reason }, error: null });
      return Promise.resolve({ data: null, error: null });
    },
    from: () => ({ insert: () => Promise.resolve({ data: [], error: null }) }),
  });

  for (const reason of ["glucose_off", "unit_required", "unit_mismatch", "unusual_value", "future_time", "guardian_required"]) {
    // deno-lint-ignore no-explicit-any
    const out = await executeTool(doorErr(reason) as any, ADULT, LOG_GLUCOSE_TOOL_NAME, {
      value: 120,
      unit: "mg_dl",
    }, {}, freshContext(ADULT), SCOPE);
    assert(out.startsWith("مرفوض:"), reason);
  }
});
