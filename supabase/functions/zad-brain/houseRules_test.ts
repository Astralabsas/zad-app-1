import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { amountsIn } from "../_shared/houseRules.ts";
import { execFamilyDay } from "./familyDayTool.ts";
import { executeTool } from "./index.ts";
import { freshContext } from "./validators.ts";

type Row = Record<string, unknown>;
const ME = "11111111-1111-4111-8111-111111111111";
const SCOPE = { source: "app_chat", runId: "rules-run-1" } as const;

function db(line: number | null, rpcReply: unknown = null, minor = false) {
  const tables: Record<string, Row[]> = {
    family_members: [{ user_id: ME, family_id: "fam", is_home: true, role: "admin" }],
    zad_users: [{ id: ME, timezone: "Africa/Cairo", country: "EG" }],
    zad_household_staff: [], zad_trips: [],
    family_groups: [{ id: "fam", two_ok_above: line }],
    zad_appointments: [{ id: "a1", title: "عملية", kind: "medical", starts_at: "2026-12-20T09:00:00Z", user_id: ME, status: "upcoming", for_person: null, expected_cost: 5000 }],
  };
  return {
    from: (table: string) => {
      let rows = tables[table] ?? [], single = false;
      const b: Record<string, unknown> = {};
      for (const m of ["select", "order", "limit"]) b[m] = () => b;
      b.eq = (c: string, v: unknown) => (rows = rows.filter((r) => r[c] === v), b);
      b.not = () => b;
      b.gte = () => b;
      b.lte = () => b;
      b.insert = () => Promise.resolve({ error: null });
      b.maybeSingle = () => (single = true, b);
      b.then = (ok: (v: unknown) => unknown) => Promise.resolve({ data: single ? rows[0] ?? null : rows, error: null }).then(ok);
      return b;
    },
    rpc: (fn: string) => Promise.resolve({ data: fn === "zad_is_minor_user" ? minor : rpcReply, error: null }),
    // deno-lint-ignore no-explicit-any
  } as any;
}

const dayRun = async (line: number | null) => {
  Deno.env.set("ZAD_FAMILY_MESH", "1");
  try { return await execFamilyDay(db(line), ME, { day: "2026-12-20" }); } finally { Deno.env.delete("ZAD_FAMILY_MESH"); }
};

Deno.test("engine: a plan item at or above the house line says it needs two approvals; below or no rule is unchanged", async () => {
  const base = await dayRun(null);
  assertEquals(base.includes("موافقة مسؤولين اتنين"), false);
  assertEquals(await dayRun(5001), base);
  const over = await dayRun(5000);
  assertStringIncludes(over, "«عملية» (5000)");
  assertStringIncludes(over, "موافقة مسؤولين اتنين");
  assertStringIncludes(over, "مش قرار متخد");
  assertStringIncludes(over, "حد البيت للصرف 5000");
});

const council = (sb: unknown, input: unknown) => executeTool(sb as never, ME, "family_council", input as never, {}, freshContext(ME), SCOPE);

Deno.test("council: a money proposal or verdict at or above the line is flagged; below, no amount, or no rule is unchanged", async () => {
  const open = { action: "open", domain: "money", topic: "نجيب غسالة", options: ["غسالة 12000 جنيه", "غسالة 6 آلاف"] };
  const flagged = JSON.parse(await council(db(10000, { ok: true, session_id: "s1" }), open));
  assertEquals(flagged.needs_two_approvals, true);
  assertStringIncludes(flagged.note, "موافقة مسؤولين اتنين");
  assertEquals(JSON.parse(await council(db(20000, { ok: true, session_id: "s1" }), open)).needs_two_approvals, undefined);
  assertEquals(JSON.parse(await council(db(null, { ok: true, session_id: "s1" }), open)).needs_two_approvals, undefined);
  assertEquals(JSON.parse(await council(db(10000, { ok: true, session_id: "s1" }), { ...open, options: ["مطروح", "الساحل"] })).needs_two_approvals, undefined);
  const settled = JSON.parse(await council(db(10000, { ok: true, option: "غسالة ١٢٠٠٠ جنيه", topic: "نجيب غسالة", voters: 2 }), { action: "resolve", session_id: "s1" }));
  assertEquals(settled.needs_two_approvals, true);
  assertEquals(settled.option, "غسالة ١٢٠٠٠ جنيه");
  // القاصر يعرف إنه محتاج موافقة اتنين، من غير رقم حد البيت.
  const kid = JSON.parse(await council(db(10000, { ok: true, option: "غسالة ١٢٠٠٠ جنيه", topic: "نجيب غسالة", voters: 2 }, true), { action: "resolve", session_id: "s1" }));
  assertEquals([kid.needs_two_approvals, kid.note], [true, undefined]);
});

Deno.test("amountsIn reads only money-looking numbers", () => {
  assertEquals(amountsIn("٣ ألف جنيه و 500 ج"), [3000, 500]);
  assertEquals(amountsIn("٦ آلاف جنيه و 7 الاف ريال و2 مليون جنيه"), [6000, 7000, 2_000_000]);
  assertEquals(amountsIn("يوم 20 ديسمبر الساعة 5"), []);
});
