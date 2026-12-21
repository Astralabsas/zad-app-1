// بند ٤٩: «دفعتوا كذا» للبيت في حدود موافقة مشاركة المصروف.
import { assertEquals } from "jsr:@std/assert@1";
import { householdSpentOn, loadPaidRows, paidBefore, paidForDeals, spendingVisibleUsers } from "./ownPurchasePrice.ts";

function sb(granted: string[]) {
  const family = { select: () => family, eq: () => family, is: () => family, in: () => family, limit: () => family, maybeSingle: () => Promise.resolve({ data: { family_id: "f" } }), then: (r: (v: unknown) => unknown) => r({ data: [{ user_id: "me", family_id: "f" }, { user_id: "mum", family_id: "f" }, { user_id: "dad", family_id: "f" }], error: null }) };
  const shares = { select: () => shares, eq: () => shares, then: (r: (v: unknown) => unknown) => r({ data: granted.map((owner_id) => ({ owner_id, scope: "spending" })), error: null }) };
  return {
    from: (t: string) => t === "zad_family_shares" ? shares : family,
    // deno-lint-ignore no-explicit-any
  } as any;
}

Deno.test("only members who shared their spending are counted", async () => {
  assertEquals(await spendingVisibleUsers(sb([]), "me"), ["me"]);
  assertEquals(await spendingVisibleUsers(sb(["mum"]), "me"), ["me", "mum"]);
});

Deno.test("another member's receipt is said as the household's, naming nobody", () => {
  const row = { currency: "EGP", created_at: "2026-11-01T00:00:00Z", lines: [{ name: "رز 5 كيلو", price: 170, quantity: 1 }] };
  assertEquals(paidBefore([{ ...row, by_house: true }], "رز 5 كيلو", 150, "EGP")?.by_house, true);
  assertEquals("by_house" in (paidBefore([row], "رز 5 كيلو", 150, "EGP") ?? {}), false);
});

// فاتورة الحساب كله: بنود من بيتين مختلفين للعميل نفسه بتتحسب كلها، ومن غير فلتر على البيت في سطر المشتريات.
function fakeDb(purchases: Array<Record<string, unknown>>, tx: Array<Record<string, unknown>>) {
  const log: string[] = [];
  const builder = (table: string) => {
    const filters: Record<string, unknown[]> = {};
    // deno-lint-ignore no-explicit-any
    const b: any = {
      select: () => b, is: () => b,
      eq: (col: string) => { log.push(`${table}.eq.${col}`); return b; },
      in: (col: string, vals: unknown[]) => { log.push(`${table}.in.${col}`); filters[col] = vals; return b; },
      gte: () => b, order: () => b, limit: () => b,
      maybeSingle: () => Promise.resolve({ data: { family_id: "f" }, error: null }),
      then: (r: (v: unknown) => unknown) => {
        const src = table === "zad_purchases" ? purchases : table === "zad_transactions" ? tx : [];
        const data = src.filter((x) => Object.entries(filters).every(([c, vals]) => vals.includes(x[c])));
        return r({ data, error: null });
      },
    };
    return b;
  };
  // deno-lint-ignore no-explicit-any
  return { sb: { from: builder, rpc: () => Promise.resolve({ data: false }) } as any, log };
}

Deno.test("own purchases from every household are counted, not filtered by household", async () => {
  const purchases = [
    { user_id: "me", lines: [{ name: "رز 5 كيلو", price: 170 }], created_at: "2026-11-01T00:00:00Z", transaction_id: "t1" },
    { user_id: "me", lines: [{ name: "زيت 1 لتر", price: 90 }], created_at: "2026-11-02T00:00:00Z", transaction_id: "t2" },
    { user_id: "mum", lines: [{ name: "سكر 1 كيلو", price: 60 }], created_at: "2026-11-03T00:00:00Z", transaction_id: "t3" },
  ];
  const tx = [
    { id: "t1", currency: "EGP", user_id: "me" },
    { id: "t2", currency: "SAR", user_id: "me" },
    { id: "t3", currency: "EGP", user_id: "mum" },
  ];
  const { sb: db, log } = fakeDb(purchases, tx);
  const rows = await loadPaidRows(db, "me", Date.parse("2026-12-01T00:00:00Z"));
  // مالكش بس (mum مش شاركت مصروفها): بندين من بيتين، بعملتهم، وفاتورة mum لأ.
  assertEquals(rows.map((r) => [r.currency, r.by_house]), [["EGP", false], ["SAR", false]]);
  assertEquals(log.includes("zad_purchases.in.user_id"), true);
  assertEquals(log.some((l) => l.startsWith("zad_purchases.eq.")), false);
});

Deno.test("own scope never reads other members, even if they shared", async () => {
  const purchases = [
    { user_id: "me", lines: [{ name: "رز 5 كيلو", price: 170 }], created_at: "2026-11-01T00:00:00Z", transaction_id: "t1" },
    { user_id: "mum", lines: [{ name: "رز 5 كيلو", price: 160 }], created_at: "2026-11-03T00:00:00Z", transaction_id: "t3" },
  ];
  const tx = [{ id: "t1", currency: "EGP", user_id: "me" }, { id: "t3", currency: "EGP", user_id: "mum" }];
  const { sb: db } = fakeDb(purchases, tx);
  const own = await loadPaidRows(db, "me", Date.parse("2026-12-01T00:00:00Z"), "own");
  assertEquals(own.map((r) => r.by_house), [false]);
});

Deno.test("household total sums the allowed rows in the deal's currency only", () => {
  const rows = [
    { currency: "EGP", lines: [{ name: "رز 5 كيلو", price: 170 }] },
    { currency: "EGP", lines: [{ name: "رز 5 كيلو", price: 160 }, { name: "زيت 1 لتر", price: 90 }], by_house: true },
    { currency: "SAR", lines: [{ name: "رز 5 كيلو", price: 50 }] },
  ];
  assertEquals(householdSpentOn(rows, "رز 5 كيلو", "EGP"), { total: 330, currency: "EGP" });
  assertEquals(householdSpentOn(rows, "عدس", "EGP"), null);
});

Deno.test("paidForDeals: primary is own-only; household line only for admin", async () => {
  const mk = (role: string) => {
    const purchases = [
      { user_id: "me", lines: [{ name: "رز 5 كيلو", price: 170 }], created_at: "2026-11-01T00:00:00Z", transaction_id: "t1" },
      { user_id: "mum", lines: [{ name: "رز 5 كيلو", price: 160 }], created_at: "2026-11-03T00:00:00Z", transaction_id: "t3" },
    ];
    const tx = [{ id: "t1", currency: "EGP", user_id: "me" }, { id: "t3", currency: "EGP", user_id: "mum" }];
    const { sb: db } = fakeDb(purchases, tx);
    const base = db.from;
    // deno-lint-ignore no-explicit-any
    db.from = (t: string): any => {
      if (t === "zad_family_shares") {
        // deno-lint-ignore no-explicit-any
        const sh: any = { select: () => sh, eq: () => sh, then: (f: (v: unknown) => unknown) => f({ data: [{ owner_id: "mum", scope: "spending" }], error: null }) };
        return sh;
      }
      if (t !== "family_members") return base(t);
      let r = "";
      // deno-lint-ignore no-explicit-any
      const b: any = { select: () => b, eq: (c: string, v: string) => { if (c === "role") r = v; return b; }, limit: () => b,
        maybeSingle: () => Promise.resolve({ data: { family_id: "f" }, error: null }),
        then: (f: (v: unknown) => unknown) => f({ data: r === role ? [{ role }] : r ? [] : [{ user_id: "me", family_id: "f", is_home: true }, { user_id: "mum", family_id: "f" }], error: null }) };
      return b;
    };
    db.rpc = (_: string, a: { p_owner: string }) => Promise.resolve({ data: a.p_owner === "mum" });
    return db;
  };
  const items = [{ item: "رز 5 كيلو", price: 150, currency: "EGP" }];
  const admin = await paidForDeals(mk("admin"), "me", items);
  assertEquals(admin.paid[0]?.price, 170);
  assertEquals(admin.paid[0]?.by_house, undefined);
  assertEquals(admin.house[0], { total: 330, currency: "EGP" });
  const member = await paidForDeals(mk("member"), "me", items);
  assertEquals(member.paid[0]?.price, 170);
  assertEquals(member.house[0], null);
});
