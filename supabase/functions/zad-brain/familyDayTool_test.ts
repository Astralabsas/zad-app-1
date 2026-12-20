import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { CHAT_TOOLS } from "./chatTools.ts";
import { resolveMemberLifeProfile, type MeshMember } from "../_shared/familyAgentMesh.ts";
import { buildFamilyDay } from "../_shared/or/familyDay.ts";
import { type DayHandoffPort, execFamilyDay } from "./familyDayTool.ts";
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
  assert(MUTATING_TOOLS.includes("plan_family_day"));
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

// 8.3: الخطة بتعرف أفراد البيت. الموجود مخزّن للفرد: member_kind وbirth_year بس (مفيش مصدر لأوقات راحة أو دوا أو مذاكرة).
const GRAND = "33333333-3333-4333-8333-333333333333";
const TEEN = "44444444-4444-4444-8444-444444444444";
const mem = (userId: string, alias: string, over: Partial<MeshMember> = {}): MeshMember =>
  ({ userId, memberId: userId, alias, role: "member", chatId: null, familyId: "fam", ...over });
const homePort = (members: MeshMember[] | "fail"): DayHandoffPort => ({
  household: () => members === "fail" ? Promise.reject(new Error("x")) : Promise.resolve({ sender: mem(ME, "بابا", { role: "admin" }), members }),
  insert: () => Promise.resolve(null),
  sent: () => Promise.resolve(false),
});
const forPerson = (a: Row, who: string): Row => ({ ...a, for_person: who });
const outing = forPerson(appt("a2", "كافيه", "personal", "2026-12-20T15:30:00Z"), "جدو");
const run = (members: MeshMember[] | "fail", rows: Row[] = [outing]) =>
  execFamilyDay(fakeSb({ zad_appointments: rows }), ME, day, undefined, homePort(members));
const rest = { ageGroup: "elder" as const, interests: [], needs: [], energyWindow: { peak: "morning" as const, protectedBlocks: [{ startMin: 1020, endMin: 1080, reason: "rest" as const }] } };

Deno.test("8.3: an elder's appointment keeps out of the protected time; no members or a failed read leave the text as before", () =>
  withMesh("1", async () => {
    const before = await run([]);
    assertEquals(await run("fail"), before);
    const plain = await run([mem(GRAND, "جدو")]);
    assertEquals(await run([mem(GRAND, "جدو", { memberKind: "elder" })]), plain); // مفيش وقت محمي مخزّن: مفيش تغيير
    const out = await run([mem(GRAND, "جدو", { lifeProfile: rest })]);
    assertStringIncludes(out, "وقت الراحة");
    assertEquals(out.includes("كافيه» الساعة 5:30"), false);
    // اتنين بنفس الاسم: ماينربطش بحد
    assertEquals(await run([mem(GRAND, "جدو", { lifeProfile: rest }), mem(TEEN, "جدو", { lifeProfile: rest })]), before);
  }));

Deno.test("8.3: age group comes from stored kind and birth year; another member's medicine never shows", async () => {
  const profile = (m: Partial<MeshMember>) => resolveMemberLifeProfile(mem("x", "س", m), 2026).ageGroup;
  assertEquals(profile({ memberKind: "elder" }), "elder");
  assertEquals(profile({ birthYear: 1950 }), "elder");
  assertEquals(profile({ birthYear: 2012 }), "teen");
  assertEquals(profile({ birthYear: 2020 }), "child");
  assertEquals(profile({}), "adult");
  const prob = buildFamilyDay({
    familyId: "f", me: ME, day, timeZone: "Africa/Cairo", appts: [], trips: [], drivers: [], available: null, currency: "",
    members: [mem(GRAND, "جدو", { birthYear: 1950 })],
  } as never);
  assertEquals(prob.members.length, 1);
  assertEquals(buildFamilyDay({ familyId: "f", me: ME, day: "2026-12-20", timeZone: "Africa/Cairo", appts: [], trips: [], drivers: [], available: null, currency: "" }).members, []);
  await withMesh("1", async () => {
    const secret = { ...rest, needs: ["دوا الضغط فيمودين"], interests: ["دوا الضغط فيمودين"] };
    const out = await run([mem(GRAND, "جدو", { lifeProfile: secret })]);
    assertEquals(out.includes("فيمودين"), false);
  });
});
