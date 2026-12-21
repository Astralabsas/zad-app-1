// م١.٥: رحلة كاملة: استلام الطفل من المدرسة ١٤:٠٠ بيخبط مع دكتور ماما ١٤:٠٠، وبابا فاضي. الأداة بتتنادى زي ما المخ بينادي.
import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import type { AgentHandoffRecord, MeshMember } from "../_shared/familyAgentMesh.ts";
import { type DayHandoffPort, execFamilyDay } from "./familyDayTool.ts";
import { freshContext } from "./validators.ts";

type Row = Record<string, unknown>;
const MOM = "22222222-2222-4222-8222-222222222222";
const DAD = "11111111-1111-4111-8111-111111111111";
const SON = "55555555-5555-4555-8555-555555555555";
const KID = "33333333-3333-4333-8333-333333333333";
const day = "2026-12-20";
// القاهرة شتا = UTC+2، فـ١٢:٠٠Z = ١٤:٠٠ محلي.
const appt = (id: string, title: string, kind: string, for_person: string | null): Row =>
  ({ id, title, kind, starts_at: "2026-12-20T12:00:00Z", for_person, user_id: MOM, status: "upcoming", expected_cost: null });

function fakeSb(tables: Record<string, Row[]>, calls: string[]) {
  const all: Record<string, Row[]> = {
    family_members: [{ user_id: MOM, family_id: "fam", is_home: true, role: "admin" }],
    zad_users: [{ id: MOM, timezone: "Africa/Cairo", country: "EG" }],
    zad_household_staff: [], zad_trips: [], family_groups: [{ id: "fam", two_ok_above: null }],
    ...tables,
  };
  return {
    from: (table: string) => {
      let rows = all[table] ?? [], single = false;
      const b: Record<string, unknown> = {};
      for (const m of ["select", "order", "limit"]) b[m] = () => b;
      for (const m of ["insert", "update", "upsert", "delete"]) b[m] = () => (calls.push(`${m}:${table}`), b);
      b.eq = (c: string, v: unknown) => (rows = rows.filter((r) => r[c] === v), b);
      b.not = (c: string) => (rows = rows.filter((r) => r[c] != null), b);
      b.gte = (c: string, v: string) => (rows = rows.filter((r) => String(r[c]) >= v), b);
      b.lte = (c: string, v: string) => (rows = rows.filter((r) => String(r[c]) <= v), b);
      b.maybeSingle = () => (single = true, b);
      b.then = (ok: (v: unknown) => unknown) => Promise.resolve({ data: single ? rows[0] ?? null : rows, error: null }).then(ok);
      return b;
    },
    rpc: () => Promise.resolve({ data: null, error: null }),
    // deno-lint-ignore no-explicit-any
  } as any;
}

const mem = (userId: string, alias: string, extra: Partial<MeshMember> = {}): MeshMember =>
  ({ userId, memberId: `m-${alias}`, alias, role: "member", chatId: null, familyId: "fam", memberKind: null, birthYear: null, ...extra });

Deno.test("school pickup vs mom's doctor: an adult gets the pickup, the reply says why, nothing is written before approval", async () => {
  Deno.env.set("ZAD_FAMILY_MESH", "1");
  try {
    const rows: AgentHandoffRecord[] = [];
    const writes: string[] = [];
    const members = [mem(MOM, "ماما", { role: "admin" }), mem(DAD, "بابا"), mem(SON, "أحمد"), mem(KID, "يوسف", { memberKind: "child" })];
    const port: DayHandoffPort = {
      household: () => Promise.resolve({ sender: members[0], members }),
      insert: (r) => (rows.push(r), Promise.resolve(null)),
      sent: (_f, to, key) => Promise.resolve(rows.some((r) => r.to_user_id === to && r.payload.plan_key === key)),
    };
    const sb = fakeSb({
      zad_appointments: [appt("a1", "دكتور", "medical", null), appt("a2", "استلام يوسف من المدرسة", "personal", "بابا")],
    }, writes);

    const run = (input: Record<string, unknown>, said?: string) =>
      execFamilyDay(sb, MOM, { day, ...input }, said === undefined ? freshContext(MOM) : { ...freshContext(MOM), said }, port);

    // 1) plan: says why (the clash, by name and time) and hands the pickup to Dad only.
    const out = await run({});
    assertStringIncludes(out, "تعارض وقت بين «دكتور» و«استلام يوسف من المدرسة»");
    assertStringIncludes(out, "٢:٠٠ م");
    assertStringIncludes(out, "بابا: «استلام يوسف من المدرسة»");
    assertEquals(out.includes("يوسف:"), false); // the child gets no part of his own
    const key = out.match(/plan_key=(\S+)/)?.[1] ?? "";
    assertEquals(key.length > 0, true);
    assertEquals(rows.length, 0);
    assertEquals(writes, []);

    // 2) apply without explicit approval is refused, still nothing written.
    assertStringIncludes(await run({ action: "apply", plan_key: key }, "وريني الأول"), "موافقة العميل الصريحة");
    assertEquals(rows.length, 0);

    // 3) approved: exactly one handoff row, to Dad, never to the child or the son.
    const done = await run({ action: "apply", plan_key: key }, "اه تمام");
    assertStringIncludes(done, "اتسجّل للتوصيل");
    assertEquals(rows.length, 1);
    assertEquals(rows[0].to_user_id, DAD);
    assertStringIncludes(String(rows[0].payload.message), "استلام يوسف من المدرسة");
    assertEquals(rows.some((r) => r.to_user_id === KID || r.to_user_id === SON), false);
    assertEquals(writes, []); // handoff rows go through the port, no direct table writes
  } finally { Deno.env.delete("ZAD_FAMILY_MESH"); }
});
