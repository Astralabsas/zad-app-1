import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { assignDriverTrip, findActiveDrivers } from "./driverTrips.ts";
import { buildCandidates, driverDispatchPrompt } from "./awareWiring.ts";
import { CHAT_TOOLS, runTool } from "./index.ts";
import { TOOLS } from "./toolDefs.ts";
import { CHILD_BLOCKED_TOOLS, freshContext, MUTATING_TOOLS, validateTool } from "./validators.ts";

type Row = Record<string, unknown>;

const FAM_A = "fam-driver-a";
const FAM_B = "fam-driver-b";
const DAD = "11111111-1111-4111-8111-111111111111";
const MOM = "22222222-2222-4222-8222-222222222222";
const BRO = "33333333-3333-4333-8333-333333333333";
const KID = "44444444-4444-4444-8444-444444444444";
const DRIVER_1_USER = "55555555-5555-4555-8555-555555555555";
const DRIVER_2_USER = "66666666-6666-4666-8666-666666666666";

const SCOPE = { source: "app_chat", runId: "driver-test-run" } as const;

function fakeSb(seed: Partial<Record<string, Row[]>> = {}) {
  const tables: Record<string, Row[]> = {
    family_members: [
      { id: "fm-dad", family_id: FAM_A, is_home: true, user_id: DAD, role: "admin", alias: "بابا", member_kind: "adult", birth_year: 1985, balance: 99999 },
      { id: "fm-mom", family_id: FAM_A, is_home: true, user_id: MOM, role: "parent", alias: "ماما", member_kind: "adult", birth_year: 1987 },
      { id: "fm-bro", family_id: FAM_A, is_home: true, user_id: BRO, role: "member", alias: "كريم", member_kind: "adult", birth_year: 1995 },
      { id: "fm-kid", family_id: FAM_A, is_home: true, user_id: KID, role: "child", alias: "يوسف", member_kind: "child", birth_year: 2016 },
    ],
    zad_household_staff: [
      { id: "st-drv-1", family_id: FAM_A, user_id: DRIVER_1_USER, kind: "driver", label: "أبو خالد", created_at: "2026-12-01T10:00:00Z" },
      { id: "st-drv-unclaimed", family_id: FAM_A, user_id: null, kind: "driver", label: "سائق جديد", created_at: "2026-12-02T10:00:00Z" },
      { id: "st-maid", family_id: FAM_A, user_id: "77777777-7777-4777-8777-777777777777", kind: "maid", label: "مساعدة", created_at: "2026-12-03T10:00:00Z" },
      { id: "st-other-fam", family_id: FAM_B, user_id: "88888888-8888-4888-8888-888888888888", kind: "driver", label: "سائق تاني", created_at: "2026-12-04T10:00:00Z" },
    ],
    zad_trips: [],
    agent_actions: [],
    zad_guard_events: [],
    ...seed,
  };

  const sb = {
    from: (table: string) => {
      const filters: Array<(r: Row) => boolean> = [];
      let single = false;
      let pending: Row[] | null = null;
      const b: Record<string, unknown> = {};
      for (const m of ["select", "order", "limit"]) b[m] = () => b;
      b.eq = (c: string, v: unknown) => (filters.push((r) => r[c] === v), b);
      b.is = (c: string, v: unknown) => (filters.push((r) => (v === null ? r[c] == null : r[c] === v)), b);
      b.not = (c: string, op: string, v: unknown) => {
        if (op === "is" && v === null) filters.push((r) => r[c] != null);
        return b;
      };
      b.maybeSingle = () => (single = true, b);
      b.single = () => (single = true, b);
      b.insert = (row: Row | Row[]) => {
        const list = (Array.isArray(row) ? row : [row]).map((r) => ({ id: crypto.randomUUID(), created_at: "2026-12-17T10:00:00Z", ...r }));
        (tables[table] ??= []).push(...list);
        pending = list;
        return b;
      };
      b.then = (ok: (v: unknown) => unknown) => {
        const matched = pending ?? (tables[table] ?? []).filter((r) => filters.every((f) => f(r)));
        return Promise.resolve({ data: single ? matched[0] ?? null : matched, error: null }).then(ok);
      };
      return b;
    },
    rpc: (name: string, args: Record<string, unknown> = {}) => {
      if (name === "zad_is_minor_user") return Promise.resolve({ data: args.p_who === KID, error: null });
      return Promise.resolve({ data: null, error: null });
    },
  };
  // deno-lint-ignore no-explicit-any
  return { tables, sb: sb as any };
}

Deno.test("assign_driver_trip tool registration, mutating set, and child guard", () => {
  assert(CHAT_TOOLS.some((t) => t.name === "assign_driver_trip"));
  assert(TOOLS.some((t) => t.name === "assign_driver_trip"));
  assert(MUTATING_TOOLS.includes("assign_driver_trip"));
  assert(CHILD_BLOCKED_TOOLS.includes("assign_driver_trip"));
});

Deno.test("findActiveDrivers resolves only claimed drivers in the target family", async () => {
  const { sb } = fakeSb();
  const drivers = await findActiveDrivers(sb, FAM_A);
  assertEquals(drivers.map((d) => d.id), ["st-drv-1"]);
  assertEquals(drivers[0].label, "أبو خالد");
});

Deno.test("admin and parent can assign driver trip; zero money/health/balance leaked", async () => {
  const { sb, tables } = fakeSb();
  const ctx = freshContext(DAD);
  const res = JSON.parse(await runTool(
    sb,
    DAD,
    "assign_driver_trip",
    { title: "توصيل الأولاد للمدرسة", place: "مدرسة النور", at: "2026-12-18T07:30:00Z" },
    { family: { mine: { role: "admin" } } },
    ctx,
    SCOPE,
  ));
  assertEquals(res.ok, true);
  assertEquals(res.staff_id, "st-drv-1");
  assertEquals(res.driver_label, "أبو خالد");
  assertEquals(res.status, "pending");
  assertEquals(tables.zad_trips.length, 1);
  assertEquals(tables.zad_trips[0].family_id, FAM_A);
  assertEquals(tables.zad_trips[0].staff_id, "st-drv-1");
  assertEquals(tables.zad_trips[0].status, "pending");
  assert(!JSON.stringify(tables.zad_trips[0]).includes("99999"));
  assert(!("balance" in tables.zad_trips[0]));
  assertEquals(tables.agent_actions.length, 1);

  // Parent role also allowed
  const momRes = JSON.parse(await runTool(
    sb,
    MOM,
    "assign_driver_trip",
    { title: "إحضار طلبات البيت", place: "كارفور" },
    { family: { mine: { role: "parent" } } },
    freshContext(MOM),
    SCOPE,
  ));
  assertEquals(momRes.ok, true);
  assertEquals(tables.zad_trips.length, 2);
});

Deno.test("minor/child and non-admin member are blocked from assigning driver trips", async () => {
  const { sb, tables } = fakeSb();

  // Child blocked at validateTool boundary
  const kidSnap = { family: { mine: { role: "child" } } };
  const v = await validateTool("assign_driver_trip", { title: "توصيل" }, kidSnap, freshContext(KID));
  assertEquals(v.ok, false);
  if (!v.ok) assertStringIncludes(v.reason, "حساب طفل");

  // Direct call as minor also refused
  const kidDirect = await assignDriverTrip(sb, KID, { title: "توصيل" }, freshContext(KID), SCOPE);
  assertStringIncludes(kidDirect, "مرفوض:");

  // Non-admin adult member refused
  const broDirect = await runTool(
    sb,
    BRO,
    "assign_driver_trip",
    { title: "توصيل كريم" },
    { family: { mine: { role: "member" } } },
    freshContext(BRO),
    SCOPE,
  );
  assertStringIncludes(broDirect, "مرفوض:");
  assertEquals(tables.zad_trips.length, 0);
});

Deno.test("unclaimed driver is refused and multiple active drivers disambiguate by label", async () => {
  const { sb: noClaimSb } = fakeSb({
    zad_household_staff: [{ id: "st-unclaimed", family_id: FAM_A, user_id: null, kind: "driver", label: "سائق" }],
  });
  const noClaimRes = await assignDriverTrip(noClaimSb, DAD, { title: "مشوار" });
  assertStringIncludes(noClaimRes, "مفيش سائق مفعّل");

  const { sb: multiSb, tables: multiTables } = fakeSb({
    zad_household_staff: [
      { id: "st-1", family_id: FAM_A, user_id: DRIVER_1_USER, kind: "driver", label: "أبو خالد", created_at: "2026-12-01T10:00:00Z" },
      { id: "st-2", family_id: FAM_A, user_id: DRIVER_2_USER, kind: "driver", label: "أبو فهد", created_at: "2026-12-02T10:00:00Z" },
    ],
  });
  const ambiguous = await assignDriverTrip(multiSb, DAD, { title: "مشوار المطار" });
  assertStringIncludes(ambiguous, "أكتر من سائق");

  const targeted = JSON.parse(await assignDriverTrip(multiSb, DAD, { title: "مشوار المطار", driver_label: "أبو فهد" }));
  assertEquals(targeted.ok, true);
  assertEquals(targeted.staff_id, "st-2");
  assertEquals(multiTables.zad_trips[0].staff_id, "st-2");
});

Deno.test("awareWiring offers driver dispatch alongside pickBackupMember when driverAvailable", () => {
  const now = new Date("2026-12-15T10:00:00Z");
  const members = [
    { id: "m-dad", userId: "u-dad", alias: "بابا", role: "admin", birth_year: 1982 },
    { id: "m-uncle", userId: "u-uncle", alias: "خالد", role: "member", birth_year: 1988 },
  ];
  const cands = buildCandidates(
    [
      { id: "a1", title: "دكتور أسنان سلمى", starts_at: "2026-12-16T09:00:00Z", kind: "medical", for_person: "سلمى" },
      { id: "a2", title: "توصيل أوراق", starts_at: "2026-12-16T09:15:00Z", kind: "other", for_person: "سلمى" },
    ],
    [],
    [],
    now,
    null,
    [],
    {
      viewerId: "u-dad",
      viewerAliases: ["بابا"],
      members,
      appointments: [],
      choreCounts: { "m-uncle": 5 },
      careResponsibleIds: [],
      driverAvailable: true,
      driverLabel: "أبو خالد",
    },
  );
  assertEquals(cands[0].kind, "schedule");
  assertEquals(cands[0].alternatives[0], "خالد فاضي وقتها ودايماً بيساعد — تحب أبلغه؟");
  assertEquals(cands[0].alternatives[1], driverDispatchPrompt("أبو خالد"));
  assertStringIncludes(cands[0].alternatives[1], "أبو خالد");
});
