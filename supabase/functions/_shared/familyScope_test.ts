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

Deno.test("scope: adult sees adult shared memory with alias; child note and non-member note are dropped", async () => {
  const sb = fake(base);
  const sc = await loadFamilyScope(sb, "mum");
  const facts = await sharedFacts<{ id: string; user_id: string }>(sb, sc);
  assertEquals(facts.map((f) => [f.id, f.shared_by]), [["1", "بابا"]]);
});

Deno.test("scope: a minor viewer reads no shared memory and no one's medicines", async () => {
  const sb = fake(base);
  const sc = await loadFamilyScope(sb, "kid");
  assertEquals(await sharedFacts(sb, sc), []);
  assertEquals(sc.can("mum", "medicines"), false);
});

Deno.test("scope: consent flips schedule and spending; a stranger is always refused", async () => {
  const tables = { ...base, zad_family_shares: [{ owner_id: "dad", viewer_id: "mum", scope: "spending", status: "granted" }, { owner_id: "dad", viewer_id: "mum", scope: "tasks", status: "pending" }], zad_users: [{ id: "dad", share_rest_times: true }] };
  const sc = await loadFamilyScope(fake(tables), "mum");
  assertEquals(sc.can("dad", "spending"), true);
  assertEquals(sc.can("dad", "tasks"), false);
  assertEquals(sc.can("dad", "schedule"), true);
  assertEquals(sc.can("kid", "schedule"), true); // guardian
  assertEquals(sc.can("out", "memory"), false);
  assertEquals((await loadFamilyScope(fake(tables), "dad")).can("mum", "schedule"), false);
});

Deno.test("scope: unreadable child list fails closed for everyone else", async () => {
  const sc = await loadFamilyScope(fake(base, ["zad_household_members"]), "mum");
  assertEquals(sc.degraded, true);
  assertEquals(sc.can("dad", "memory"), false);
  assertEquals(await sharedFacts(fake(base), sc), []);
});

Deno.test("scope: grants needs an explicit share, can() alone (open adult pharmacy) is not enough", async () => {
  const sb = fake({ ...base, zad_family_shares: [{ viewer_id: "mum", owner_id: "dad", scope: "medicines", status: "granted" }] });
  const sc = await loadFamilyScope(sb, "mum");
  assertEquals([sc.grants("dad", "medicines"), sc.grants("kid", "medicines"), sc.can("kid", "medicines")], [true, false, false]);
  const open = await loadFamilyScope(fake(base), "mum");
  assertEquals([open.can("dad", "medicines"), open.grants("dad", "medicines")], [true, false]);
});

const flagged = {
  ...base,
  family_members: [...base.family_members.map((r) => ({ ...r, child_mode: r.role === "child" })), { ...m("son", "member", "ابن"), child_mode: true }],
  zad_memory: [...base.zad_memory, { id: "4", user_id: "son", family_id: "f", note: "سر الابن" }],
};

Deno.test("scope: child mode makes a minor even when the role still says member", async () => {
  const son = await loadFamilyScope(fake(flagged), "son");
  assertEquals(await sharedFacts(fake(flagged), son), []);
  assertEquals(son.can("dad", "memory"), false);
  const mum = await loadFamilyScope(fake(flagged), "mum");
  assertEquals([mum.can("son", "schedule"), mum.can("son", "memory")], [true, false]);
  assertEquals((await loadFamilyScope(fake(flagged), "dad")).can("son", "schedule"), false);
});

Deno.test("scope: an unreadable member list (child mode unknown) shares nothing", async () => {
  const sc = await loadFamilyScope(fake(flagged, ["family_members"]), "son", "f");
  assertEquals([sc.degraded, sc.can("mum", "memory"), sc.can("dad", "spending")], [true, false, false]);
  assertEquals(await sharedFacts(fake(flagged), sc), []);
});
