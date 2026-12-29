// بند ٤٩: «دفعتوا كذا» للبيت في حدود موافقة مشاركة المصروف.
import { assertEquals } from "jsr:@std/assert@1";
import { householdSpentOn, loadPaidRows, ownShopPrices, paidBefore, paidForDeals, spendingVisibleUsers } from "./ownPurchasePrice.ts";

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

function fullDb(opts: {
  purchases: Array<Record<string, unknown>>;
  tx: Array<Record<string, unknown>>;
  users?: Array<Record<string, unknown>>;
  usersError?: boolean;
  granted?: string[];
}) {
  const queries: Array<{ table: string; select: string; inFilters: Record<string, unknown[]> }> = [];
  const builder = (table: string) => {
    const inFilters: Record<string, unknown[]> = {};
    let sel = "";
    // deno-lint-ignore no-explicit-any
    const b: any = {
      select: (s: string) => { sel = s; return b; },
      is: () => b,
      eq: () => b,
      in: (col: string, vals: unknown[]) => { inFilters[col] = vals; return b; },
      gte: () => b, order: () => b, limit: () => b,
      maybeSingle: () => Promise.resolve({ data: { family_id: "f" }, error: null }),
      then: (r: (v: unknown) => unknown) => {
        queries.push({ table, select: sel, inFilters: { ...inFilters } });
        if (table === "family_members") {
          return r({ data: [{ user_id: "me", family_id: "f" }, { user_id: "mum", family_id: "f" }], error: null });
        }
        if (table === "zad_family_shares") {
          return r({ data: (opts.granted ?? []).map((owner_id) => ({ owner_id, scope: "spending" })), error: null });
        }
        if (table === "zad_users") {
          if (opts.usersError) return r({ data: null, error: { message: "boom" } });
          const src = opts.users ?? [];
          const data = src.filter((x) => Object.entries(inFilters).every(([c, vals]) => vals.includes(x[c])));
          return r({ data, error: null });
        }
        const src = table === "zad_purchases" ? opts.purchases : table === "zad_transactions" ? opts.tx : [];
        const data = src.filter((x) => Object.entries(inFilters).every(([c, vals]) => vals.includes(x[c])));
        return r({ data, error: null });
      },
    };
    return b;
  };
  // deno-lint-ignore no-explicit-any
  return { sb: { from: builder } as any, queries };
}

Deno.test("loadPaidRows: null/blank currency uses owner zad_users.currency; foreign currency kept; no extra query when stated", async () => {
  const purchases = [
    { user_id: "me", lines: [{ name: "رز 1 كيلو", price: 45, quantity: 1 }], created_at: "2026-11-10T10:00:00Z", transaction_id: "t1" },
    { user_id: "me", lines: [{ name: "قهوة 250 جم", price: 12, quantity: 1 }], created_at: "2026-11-11T10:00:00Z", transaction_id: "t2" },
    { user_id: "mum", lines: [{ name: "سكر 1 كيلو", price: 18, quantity: 1 }], created_at: "2026-11-12T10:00:00Z", transaction_id: "t3" },
  ];
  const tx = [
    { id: "t1", currency: null, user_id: "me", merchant_name: "كارفور" },
    { id: "t2", currency: "USD", user_id: "me", merchant_name: "ستاربكس" },
    { id: "t3", currency: "  ", user_id: "mum", merchant_name: "بنده" },
  ];
  const users = [
    { id: "me", currency: "EGP" },
    { id: "mum", currency: "SAR" },
  ];
  const { sb: db, queries } = fullDb({ purchases, tx, users, granted: ["mum"] });
  const rows = await loadPaidRows(db, "me", Date.parse("2026-12-01T00:00:00Z"), "shared");
  assertEquals(rows.map((r) => [r.currency, r.by_house]), [["EGP", false], ["USD", false], ["SAR", true]]);
  assertEquals(queries.filter((q) => q.table === "zad_users" && q.select === "id,currency").length, 1);

  // لما كل العملات مكتوبة صراحةً، مفيش query لـ zad_users خالص
  const { sb: db2, queries: q2 } = fullDb({
    purchases: [purchases[1]],
    tx: [tx[1]],
    users,
  });
  const stated = await loadPaidRows(db2, "me", Date.parse("2026-12-01T00:00:00Z"), "own");
  assertEquals(stated[0].currency, "USD");
  assertEquals(q2.filter((q) => q.table === "zad_users").length, 0);
});

Deno.test("loadPaidRows: unreadable or missing home currency stays null and is excluded from price/spend helpers", async () => {
  const purchases = [
    { user_id: "me", lines: [{ name: "رز 1 كيلو", price: 45, quantity: 1 }], created_at: "2026-11-10T10:00:00Z", transaction_id: "t1" },
  ];
  const tx = [{ id: "t1", currency: null, user_id: "me", merchant_name: "كارفور" }];

  const { sb: errDb } = fullDb({ purchases, tx, usersError: true });
  const rowsErr = await loadPaidRows(errDb, "me", Date.parse("2026-12-01T00:00:00Z"), "own");
  assertEquals(rowsErr[0].currency, null);
  assertEquals(paidBefore(rowsErr, "رز 1 كيلو", 40, "EGP"), null);
  assertEquals(householdSpentOn(rowsErr, "رز 1 كيلو", "EGP"), null);
  assertEquals(ownShopPrices(rowsErr, "رز", "EGP"), []);

  const { sb: emptyDb } = fullDb({ purchases, tx, users: [{ id: "me", currency: "  " }] });
  const rowsEmpty = await loadPaidRows(emptyDb, "me", Date.parse("2026-12-01T00:00:00Z"), "own");
  assertEquals(rowsEmpty[0].currency, null);
});

Deno.test("loadPaidRows: shop from merchant_name, strict title fallback, and by_house never reads or returns shop", async () => {
  const purchases = [
    { user_id: "me", lines: [{ name: "لبن 1 لتر", price: 45 }], created_at: "2026-11-01T10:00:00Z", transaction_id: "t1" },
    { user_id: "me", lines: [{ name: "لبن 1 لتر", price: 44 }], created_at: "2026-11-02T10:00:00Z", transaction_id: "t2" },
    { user_id: "me", lines: [{ name: "طماطم", price: 20 }, { name: "خيار", price: 15 }], created_at: "2026-11-03T10:00:00Z", transaction_id: "t3" },
    { user_id: "me", lines: [{ name: "طماطم", price: 25 }], created_at: "2026-11-04T10:00:00Z", transaction_id: "t4" },
    { user_id: "me", lines: [{ name: "رز 1 كيلو", price: 42 }], created_at: "2026-11-05T10:00:00Z", transaction_id: "t5" },
    { user_id: "me", lines: [{ name: "سكر 1 كيلو", price: 40 }], created_at: "2026-11-06T10:00:00Z", transaction_id: "t6" },
    { user_id: "me", lines: [{ name: "شاي", price: 35 }], created_at: "2026-11-07T10:00:00Z", transaction_id: "t7" },
    { user_id: "me", lines: [{ name: "مكرونة", price: 25 }], created_at: "2026-11-08T10:00:00Z", transaction_id: "t8" },
    { user_id: "mum", lines: [{ name: "لبن 1 لتر", price: 40 }], created_at: "2026-11-09T10:00:00Z", transaction_id: "t9" },
  ];
  const tx = [
    { id: "t1", currency: "EGP", user_id: "me", merchant_name: "كارفور", title: "مشتريات البيت" },
    { id: "t2", currency: "EGP", user_id: "me", merchant_name: "com.google.android.apps.messaging", title: "سبينس" },
    { id: "t3", currency: "EGP", user_id: "me", merchant_name: null, title: "طماطم وخيار" },
    { id: "t4", currency: "EGP", user_id: "me", merchant_name: "com.whatsapp", title: "2 كيلو طماطم" },
    { id: "t5", currency: "EGP", user_id: "me", merchant_name: null, title: "مشتريات البيت" },
    { id: "t6", currency: "EGP", user_id: "me", merchant_name: null, title: "سكر، رز، زيت" },
    { id: "t7", currency: "EGP", user_id: "me", merchant_name: null, title: "Groceries" },
    { id: "t8", currency: "EGP", user_id: "me", merchant_name: null, title: "هايبر النيل الكبير فرع مدينة نصر الجديد" },
    { id: "t9", currency: "EGP", user_id: "mum", merchant_name: "سعودي ماركت", title: "سعودي" },
  ];
  const { sb: db, queries } = fullDb({ purchases, tx, granted: ["mum"] });
  const rows = await loadPaidRows(db, "me", Date.parse("2026-12-01T00:00:00Z"), "shared");
  assertEquals(rows.map((r) => r.shop), [
    "كارفور", // من merchant_name
    "سبينس", // تجاهل اسم الباكدج وخد title قصير ونظيف
    null, // عنوان مطابق لبنود الفاتورة
    null, // عنوان فيه كمية+وحدة
    null, // فئة عامة
    null, // قايمة أصناف بفواصل
    null, // فئة عامة إنجليزي
    null, // طويل (> 4 كلمات)
    null, // by_house = true
  ]);

  // نتأكد إن استعلام zad_transactions لـ mum ماقراش merchant_name ولا title أصلاً
  const txQueries = queries.filter((q) => q.table === "zad_transactions");
  const mumQuery = txQueries.find((q) => (q.inFilters.user_id ?? []).includes("mum"));
  assertEquals(mumQuery?.select, "id,currency");
  const myQuery = txQueries.find((q) => (q.inFilters.user_id ?? []).includes("me"));
  assertEquals(myQuery?.select, "id,currency,merchant_name,title");
});
