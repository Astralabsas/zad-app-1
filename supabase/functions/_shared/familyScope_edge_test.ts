import { assertEquals } from "jsr:@std/assert@1";
import { loadFamilyScope, sharedFacts } from "./familyScope.ts";

type Row = Record<string, unknown>;
function fake(tables: Record<string, Row[]>, failTables: string[] = []) {
  return {
    from(t: string) {
      let rs = tables[t] ?? [];
      const q: Record<string, unknown> = {
        select: () => q, limit: () => q, is: () => q, or: () => q,
        eq: (c: string, v: unknown) => (rs = rs.filter((r) => r[c] === v), q),
        neq: (c: string, v: unknown) => (rs = rs.filter((r) => r[c] !== v), q),
        in: (c: string, v: unknown[]) => (rs = rs.filter((r) => v.includes(r[c])), q),
        then: (ok: (v: unknown) => unknown) => Promise.resolve(failTables.includes(t) ? { data: null, error: { message: "x" } } : { data: rs, error: null }).then(ok),
      };
      return q;
    },
  } as never;
}
const m = (user_id: string, role: string, alias: string) => ({ user_id, role, alias, family_id: "f", is_home: true });
const base = {
  family_members: [m("mum", "admin", "ماما"), m("dad", "member", "بابا"), m("kid", "child", "ولد"), m("out", "member", "x")].map((r, i) => i === 3 ? { ...r, family_id: "g" } : r),
  zad_memory: [
    { id: "1", user_id: "dad", family_id: "f", note: "قسط العربية" },
    { id: "2", user_id: "kid", family_id: "f", note: "سر الولد" },
    { id: "3", user_id: "out", family_id: "f", note: "غريب" },
  ],
};

Deno.test("edge: viewer with no family_members row", async () => {
  const tables = {
    family_members: [m("mum", "admin", "ماما"), m("dad", "member", "بابا"), m("kid", "child", "ولد")],
    zad_memory: [],
  };
  const sb = fake(tables);
  const sc = await loadFamilyScope(sb, "stranger");
  assertEquals(sc.familyId, null);
  assertEquals(sc.members, []);
  assertEquals(sc.can("mum", "memory"), false);
  assertEquals(sc.can("stranger", "tasks"), true);
});

Deno.test("edge: degraded mode", async () => {
  const sb = fake(base, ["zad_household_members"]);
  const sc = await loadFamilyScope(sb, "mum");
  assertEquals(sc.can("dad", "memory"), false);
  assertEquals(sc.can("mum", "tasks"), true);
});

Deno.test("edge: minor viewer", async () => {
  const sb = fake(base);
  const sc = await loadFamilyScope(sb, "kid");
  const domains = ["tasks", "goals", "spending", "budget_total", "medicines", "inventory", "memory", "schedule"] as const;
  for (const d of domains) {
    assertEquals(sc.can("mum", d), false);
    assertEquals(sc.can("dad", d), false);
  }
});

Deno.test("edge: adult viewer, other adult with no grant", async () => {
  const sb = fake(base);
  const sc = await loadFamilyScope(sb, "mum");
  assertEquals(sc.can("dad", "medicines"), true); // adult pharmacy is household-visible unless marked private
  assertEquals(sc.can("dad", "medicines", { medicinePrivate: true }), false);
  assertEquals(sc.can("dad", "memory"), true);
  assertEquals(sc.can("dad", "budget_total"), true);
});

Deno.test("edge: grant row status", async () => {
  const tablesGranted = {
    ...base,
    zad_family_shares: [{ owner_id: "dad", viewer_id: "mum", scope: "medicines", status: "granted" }],
  };
  const scGranted = await loadFamilyScope(fake(tablesGranted), "mum");
  assertEquals(scGranted.can("dad", "medicines", { medicinePrivate: true }), true);

  const tablesRevoked = {
    ...base,
    zad_family_shares: [{ owner_id: "dad", viewer_id: "mum", scope: "medicines", status: "revoked" }],
  };
  const scRevoked = await loadFamilyScope(fake(tablesRevoked), "mum");
  assertEquals(scRevoked.can("dad", "medicines", { medicinePrivate: true }), false);
});

Deno.test("edge: sharedFacts for viewer with no family", async () => {
  const tables = {
    family_members: [m("mum", "admin", "ماما")],
    zad_memory: [{ id: "1", user_id: "mum", family_id: "f", note: "test" }],
  };
  const sb = fake(tables);
  const sc = await loadFamilyScope(sb, "stranger");
  const facts = await sharedFacts(sb, sc);
  assertEquals(facts, []);
});
