import { assertEquals } from "jsr:@std/assert@1";
import { householdMedicines } from "./householdMedicines.ts";

type Row = Record<string, unknown>;
function fake(tables: Record<string, Row[]>) {
  return {
    from(t: string) {
      let rows = tables[t] ?? [];
      const q: Record<string, unknown> = {
        select: () => q, limit: () => q, is: () => q,
        eq: (c: string, v: unknown) => (rows = rows.filter((r) => r[c] === v), q),
        in: (c: string, v: unknown[]) => (rows = rows.filter((r) => v.includes(r[c])), q),
        then: (ok: (v: unknown) => unknown) => Promise.resolve({ data: rows, error: null }).then(ok),
      };
      return q;
    },
  } as never;
}
const member = (user_id: string, role: string) => ({ user_id, role, family_id: "f" });
const med = (user_id: string, name: string, is_private = false) => ({ user_id, name, is_private });
const tables = {
  family_members: [member("mum", "admin"), member("dad", "member"), member("kid", "child")],
  zad_pharmacy_items: [med("mum", "دوا_ماما", true), med("dad", "كونكور"), med("dad", "دوا_خاص", true), med("kid", "دوا_طفل")],
};
const names = async (me: string, extra: Record<string, Row[]> = {}) =>
  (await householdMedicines(fake({ ...tables, ...extra }), me, "f")).rows.map((r) => r.name);

Deno.test("household medicines: own, another adult's non-private; never a private one or a child's without consent", async () => {
  assertEquals(await names("mum"), ["دوا_ماما", "كونكور"]);
});

Deno.test("household medicines: consent opens the child's, a child sees none", async () => {
  const shares = { zad_family_shares: [{ owner_id: "kid", viewer_id: "mum", scope: "medicines", status: "granted" }] };
  assertEquals(await names("mum", shares), ["دوا_ماما", "كونكور", "دوا_طفل"]);
  assertEquals(await names("kid"), []);
});
