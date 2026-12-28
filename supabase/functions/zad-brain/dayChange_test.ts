// Made-up names only.
import { assertEquals } from "jsr:@std/assert@1";
import type { AgentHandoffRecord, MeshMember } from "../_shared/familyAgentMesh.ts";
import { type DayHandoffPort, execFamilyDay } from "./familyDayTool.ts";
import { freshContext } from "./validators.ts";

type Row = Record<string, unknown>;
const ME = "11111111-1111-4111-8111-111111111111";
const NOURA = "22222222-2222-4222-8222-222222222222";

/** Filters what the code filters by; `or` and json paths are left to the caller of the fake. */
function fakeSb(tables: Record<string, Row[]>, log: string[] = [], broken: string[] = []) {
  return {
    from: (table: string) => {
      log.push(table);
      let rows = tables[table] ?? [], single = false;
      const b: Record<string, unknown> = {};
      for (const m of ["select", "order", "limit", "or"]) b[m] = () => b;
      b.eq = (c: string, v: unknown) => (rows = rows.filter((r) => !(c in r) || r[c] === v), b);
      b.in = (c: string, v: unknown[]) => (rows = rows.filter((r) => !(c in r) || v.includes(r[c])), b);
      b.not = (c: string) => (rows = rows.filter((r) => r[c] != null), b);
      b.gte = (c: string, v: string) => (rows = rows.filter((r) => !(c in r) || String(r[c]) >= v), b);
      b.lte = b.lt = (c: string, v: string) => (rows = rows.filter((r) => !(c in r) || String(r[c]) <= v), b);
      b.maybeSingle = () => (single = true, b);
      b.insert = (r: Row) => ((tables[table] ??= []).push({ ...r }), Promise.resolve({ error: null }));
      b.then = (ok: (v: unknown) => unknown) =>
        Promise.resolve(broken.includes(table) ? { data: null, error: { message: "boom" } } : { data: single ? rows[0] ?? null : rows, error: null }).then(ok);
      return b;
    },
    rpc: () => Promise.resolve({ data: null, error: null }),
    // deno-lint-ignore no-explicit-any
  } as any;
}

const mem = (userId: string, alias: string, role = "member"): MeshMember =>
  ({ userId, memberId: `m-${alias}`, alias, role, chatId: null, familyId: "fam", memberKind: null, birthYear: null });

Deno.test("an applied part carries what it was agreed on, and its words are as before", async () => {
  const before = Deno.env.get("ZAD_FAMILY_MESH");
  Deno.env.set("ZAD_FAMILY_MESH", "1");
  try {
    const sent: AgentHandoffRecord[] = [];
    const port: DayHandoffPort = {
      household: () => Promise.resolve({ sender: mem(ME, "سالم", "admin"), members: [mem(ME, "سالم"), mem(NOURA, "نورة")] }),
      insert: (r) => (sent.push(r), Promise.resolve(null)),
      dayParts: () => Promise.resolve([]),
    };
    const sb = fakeSb({
      family_members: [{ user_id: ME, family_id: "fam", is_home: true, role: "admin" }],
      zad_users: [{ id: ME, timezone: "Africa/Cairo", country: "EG" }],
      zad_appointments: [{ id: "a1", title: "دكتور", kind: "medical", starts_at: "2026-12-20T15:00:00Z", user_id: ME, status: "upcoming", for_person: "نورة" }],
    });
    const out = await execFamilyDay(sb, ME, { day: "2026-12-20" }, freshContext(ME), port);
    const key = out.match(/plan_key=(\S+)/)![1];
    await execFamilyDay(sb, ME, { day: "2026-12-20", action: "apply", plan_key: key }, { ...freshContext(ME), said: "اه" }, port);
    assertEquals(sent[0].payload.tasks, [{ id: "a1", title: "دكتور", start: "2026-12-20T15:00:00.000Z", end: (sent[0].payload.tasks as Row[])[0].end }]);
    assertEquals(String(sent[0].payload.message).includes("2026-12-20T"), false);
  } finally {
    before === undefined ? Deno.env.delete("ZAD_FAMILY_MESH") : Deno.env.set("ZAD_FAMILY_MESH", before);
  }
});
