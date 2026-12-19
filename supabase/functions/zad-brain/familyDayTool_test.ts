import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { CHAT_TOOLS } from "./chatTools.ts";
import { execFamilyDay } from "./familyDayTool.ts";
import { intentToolHints, scopeToolsForSpecialist } from "./specialists.ts";
import { CHILD_BLOCKED_TOOLS, freshContext, MUTATING_TOOLS, validateTool } from "./validators.ts";

type Row = Record<string, unknown>;
const ME = "11111111-1111-4111-8111-111111111111";
const OTHER = "22222222-2222-4222-8222-222222222222";
const appt = (id: string, title: string, kind: string, starts_at: string, user_id = ME): Row =>
  ({ id, title, kind, starts_at, user_id, status: "upcoming", for_person: null, expected_cost: null });
const trip = (id: string, title: string, at: string): Row => ({ id, title, at, family_id: "fam", staff_id: "d1", status: "pending" });

function fakeSb(tables: Record<string, Row[]>, role = "admin", failing = "") {
  const all: Record<string, Row[]> = {
    family_members: [{ user_id: ME, family_id: "fam", is_home: true, role }],
    zad_users: [{ id: ME, timezone: "Africa/Cairo", country: "EG" }],
    zad_household_staff: [{ id: "d1", family_id: "fam", kind: "driver", user_id: "u-d1", label: "عم سيد" }],
    ...tables,
  };
  return {
    from: (table: string) => {
      let rows = all[table] ?? [], single = false;
      const b: Record<string, unknown> = {};
      for (const m of ["select", "order", "limit"]) b[m] = () => b;
      b.eq = (c: string, v: unknown) => (rows = rows.filter((r) => r[c] === v), b);
      b.not = (c: string) => (rows = rows.filter((r) => r[c] != null), b);
      b.gte = (c: string, v: string) => (rows = rows.filter((r) => String(r[c]) >= v), b);
      b.lte = (c: string, v: string) => (rows = rows.filter((r) => String(r[c]) <= v), b);
      b.maybeSingle = () => (single = true, b);
      b.then = (ok: (v: unknown) => unknown) =>
        Promise.resolve(table === failing ? { data: null, error: { message: "x" } } : { data: single ? rows[0] ?? null : rows, error: null }).then(ok);
      return b;
    },
    rpc: () => Promise.resolve({ data: null, error: null }),
    // deno-lint-ignore no-explicit-any
  } as any;
}

async function withMesh(value: string, run: () => unknown) {
  const before = Deno.env.get("ZAD_FAMILY_MESH");
  Deno.env.set("ZAD_FAMILY_MESH", value);
  try { await run(); } finally { before === undefined ? Deno.env.delete("ZAD_FAMILY_MESH") : Deno.env.set("ZAD_FAMILY_MESH", before); }
}
const day = { day: "2026-12-20" };

Deno.test("the doctor stays and the outing moves; another member's appointment is never read", () =>
  withMesh("1", async () => {
    const out = await execFamilyDay(fakeSb({
      zad_appointments: [
        appt("a1", "دكتور", "medical", "2026-12-20T15:00:00Z"),
        appt("a2", "كافيه", "personal", "2026-12-20T15:30:00Z"),
        appt("a3", "سر", "personal", "2026-12-20T15:00:00Z", OTHER),
      ],
    }), ME, day);
    assertStringIncludes(out, "تعارض وقت بين «دكتور» و«كافيه»");
    assertStringIncludes(out, "«كافيه» يتنقل لـ6:30 م");
    assertStringIncludes(out, "من غير موافقته");
    assertEquals(out.includes("«دكتور» يت"), false);
    assertEquals(out.includes("سر"), false);
  }));

Deno.test("one driver, two trips at once: one moves; a trip does not clash with the caller's own appointment", () =>
  withMesh("1", async () => {
    const trips = [trip("t1", "مدرسة", "2026-12-20T12:00:00Z"), trip("t2", "تمرين", "2026-12-20T12:10:00Z")];
    const out = await execFamilyDay(fakeSb({ zad_trips: trips }), ME, day);
    assertStringIncludes(out, "تعارض على السواق");
    assertStringIncludes(out, "عم سيد");
    const own = [appt("a1", "دكتور", "medical", "2026-12-20T12:00:00Z")];
    assertStringIncludes(await execFamilyDay(fakeSb({ zad_trips: trips.slice(0, 1), zad_appointments: own }), ME, day), "مفيش تعارض");
  }));

Deno.test("empty day, failed read, child, bad day and flag off", async () => {
  await withMesh("1", async () => {
    assertStringIncludes(await execFamilyDay(fakeSb({}), ME, day), "مفيش مواعيد");
    assertStringIncludes(await execFamilyDay(fakeSb({}, "admin", "zad_trips"), ME, day), "مقدرتش أقرا");
    assertStringIncludes(await execFamilyDay(fakeSb({}, "child"), ME, day), "قاصر");
    assertStringIncludes(await execFamilyDay(fakeSb({}), ME, { day: "بكرة" }), "YYYY-MM-DD");
  });
  await withMesh("0", async () => assertStringIncludes(await execFamilyDay(fakeSb({}), ME, day), "مش متاح"));
});

Deno.test("wired: hinted and offered only with the flag, adults only, reads only", async () => {
  assert(CHAT_TOOLS.some((t) => t.name === "plan_family_day"));
  assert(CHILD_BLOCKED_TOOLS.includes("plan_family_day"));
  assertEquals(MUTATING_TOOLS.includes("plan_family_day"), false);
  assert((await validateTool("plan_family_day", day, null, freshContext(ME))).ok);
  assertEquals((await validateTool("plan_family_day", { day: "بكرة" }, null, freshContext(ME))).ok, false);
  const offered = () => scopeToolsForSpecialist(CHAT_TOOLS, "family").some((t) => t.name === "plan_family_day");
  await withMesh("1", () => {
    for (const q of ["رتبلي مشاوير بكرة", "عندي مواعيد متعارضة", "المشاوير بتخبط في بعض"]) {
      assert(intentToolHints(q).includes("plan_family_day"), q);
    }
    assertEquals(intentToolHints("رتبلي المطبخ").includes("plan_family_day"), false);
    assert(offered());
  });
  await withMesh("0", () => {
    assertEquals(intentToolHints("رتبلي مشاوير بكرة").includes("plan_family_day"), false);
    assertEquals(offered(), false);
  });
});
