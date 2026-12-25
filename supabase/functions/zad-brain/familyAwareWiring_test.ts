import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import {
  crowdLine,
  crowdRestockEnabled,
  crowdRestockLine,
  familyNotes,
  type FamRow,
  roleOf,
  routeNotes,
  runFamilyAware,
} from "./familyAwareWiring.ts";

const base = { family_id: "f", user_id: null, role: "member", member_kind: null, birth_year: null, balance: 100, daily_limit: null };
const mom: FamRow = { ...base, id: "m", user_id: "u1", role: "parent", alias: "ماما" };
const dad: FamRow = { ...base, id: "d", user_id: "u2", role: "parent", alias: "بابا" };
const kid: FamRow = { ...base, id: "k", alias: "سلمى", birth_year: 2020, balance: 5, daily_limit: 20 };

Deno.test("roleOf: kind, birth year, parent role", () => {
  assertEquals(roleOf(kid, 2026), "child");
  assertEquals(roleOf({ ...kid, birth_year: 2012 }, 2026), "teen");
  assertEquals(roleOf(mom, 2026), "parent");
  assertEquals(roleOf({ ...base, id: "x", alias: "x", member_kind: "teen" }, 2026), "teen");
  assertEquals(roleOf({ ...base, id: "x", alias: "x" }, 2026), "adult");
});
Deno.test("child notes go to both parents, not the child; medical appointment is dropped", () => {
  const n = familyNotes([mom, dad, kid], [{ for_person: "سلمى", kind: "medical" }, { for_person: "سلمى", kind: "family" }], 2026);
  assertEquals(n.length, 2);
  const r = routeNotes([mom, dad, kid], n, 2026);
  assertEquals([...r.keys()].sort(), ["d", "m"]);
  assertEquals(r.get("m")!.length, 2);
  assertEquals(familyNotes([mom, dad, kid], [{ for_person: "سلمى", kind: "medical" }], 2026).length, 1);
});
Deno.test("adult notes are never made", () => assertEquals(familyNotes([{ ...mom, daily_limit: 50, balance: 1 }, dad], [], 2026), []));
Deno.test("crowd line only when notably higher; no ids in the text", () => {
  const p = [{ key: "لبن", households: 4, median: 40, p25: 38, p75: 42 }];
  assertEquals(crowdLine([{ item_name: "لبن", price: 44 }], p), null);
  const l = crowdLine([{ item_name: "لبن", price: 60 }], p)!;
  assertEquals(l.text, "بيوت زيك في مدينتك بتشتري لبن بحوالي ٤٠.");
  assertEquals(crowdLine([], p), null);
});

Deno.test("4.25: the accepted responsible gets the child's note instead of every parent", () => {
  const ms = [
    { id: "p1", family_id: "f", user_id: "u1", role: "admin", alias: "بابا", member_kind: null, birth_year: 1985, balance: null, daily_limit: null },
    { id: "p2", family_id: "f", user_id: "u2", role: "admin", alias: "ماما", member_kind: null, birth_year: 1988, balance: null, daily_limit: null },
    { id: "k1", family_id: "f", user_id: null, role: "child", alias: "سارة", member_kind: "child", birth_year: 2018, balance: 5, daily_limit: 20 },
  ];
  const notes = familyNotes(ms, [], 2026);
  assertEquals([...routeNotes(ms, notes, 2026).keys()].sort(), ["p1", "p2"]);
  assertEquals([...routeNotes(ms, notes, 2026, new Map([["سارة", "u2"]])).keys()], ["p2"]);
});

Deno.test("doctor/clinic/private appointments for children are filtered out like medical", () => {
  const n = familyNotes(
    [mom, dad, kid],
    [
      { for_person: "سلمى", kind: "doctor" },
      { for_person: "سلمى", kind: "clinic" },
      { for_person: "سلمى", kind: "private" },
    ],
    2026,
  );
  // Only the low-balance note remains; no schedule note leaks private/health appointments.
  assertEquals(n.length, 1);
  assertEquals(n[0].note.kind, "money");
});

Deno.test("7.3 crowdRestockLine enforces >=3 distinct households floor and blocks health/out-of-stock rows", () => {
  // 2 distinct households -> null (even if minHomes=1 is passed!)
  assertEquals(
    crowdRestockLine(
      [
        { item_name: "زيت ذرة", store_name: "كارفور", householdId: "h1", in_stock: true, price: 85 },
        { item_name: "زيت ذرة", store_name: "كارفور", householdId: "h2", in_stock: true, price: 84 },
      ],
      ["زيت ذرة"],
      1,
    ),
    null,
  );

  // 3 reports from the SAME household -> still 1 distinct household -> null
  assertEquals(
    crowdRestockLine(
      [
        { item_name: "زيت ذرة", store_name: "كارفور", householdId: "f:fam1", in_stock: true, price: 85 },
        { item_name: "زيت ذرة", store_name: "كارفور", householdId: "f:fam1", in_stock: true, price: 83 },
        { item_name: "زيت ذرة", store_name: "كارفور", householdId: "f:fam1", in_stock: true, price: 82 },
      ],
      ["زيت ذرة"],
      3,
    ),
    null,
  );

  // Out of stock -> null
  assertEquals(
    crowdRestockLine(
      [
        { item_name: "زيت ذرة", store_name: "كارفور", householdId: "h1", in_stock: false },
        { item_name: "زيت ذرة", store_name: "كارفور", householdId: "h2", in_stock: false },
        { item_name: "زيت ذرة", store_name: "كارفور", householdId: "h3", in_stock: false },
      ],
      ["زيت ذرة"],
      3,
    ),
    null,
  );

  // Health/pharmacy category -> strictly excluded
  assertEquals(
    crowdRestockLine(
      [
        { item_name: "بنادول", store_name: "صيدلية", householdId: "h1", in_stock: true, item_category: "pharmacy" },
        { item_name: "بنادول", store_name: "صيدلية", householdId: "h2", in_stock: true, item_category: "pharmacy" },
        { item_name: "بنادول", store_name: "صيدلية", householdId: "h3", in_stock: true, item_category: "pharmacy" },
      ],
      ["بنادول"],
      3,
    ),
    null,
  );

  // >= 3 distinct households with price drop -> surfaces calm Arabic alert without leaking IDs
  const alert = crowdRestockLine(
    [
      { item_name: "زيت ذرة", store_name: "كارفور", householdId: "f:secret-hh-1", in_stock: true, price: 70, baseline_price: 100 },
      { item_name: "زيت ذرة", store_name: "كارفور", householdId: "f:secret-hh-2", in_stock: true, price: 72, baseline_price: 100 },
      { item_name: "زيت ذرة", store_name: "كارفور", householdId: "u-secret-3", in_stock: true, price: 68, baseline_price: 100 },
    ],
    ["زيت ذرة"],
    3,
  );
  assert(alert !== null);
  assertStringIncludes(alert.text, "زيت ذرة");
  assertStringIncludes(alert.text, "كارفور");
  assertStringIncludes(alert.text, "أقل من المعتاد");
  assert(!alert.text.includes("secret"));
  assertEquals(alert.key, "crowd:restock:زيت ذره");
});

Deno.test("7.3 runFamilyAware respects ZAD_CROWD_RESTOCK flag, opt-outs, minor guard, and 3-household homeMap", async () => {
  type Row = Record<string, unknown>;
  const now = new Date("2026-12-17T12:00:00Z");
  const ADULT_A = "11111111-1111-4111-8111-111111111111";
  const OPTED_OUT = "22222222-2222-4222-8222-222222222222";
  const MINOR_U = "33333333-3333-4333-8333-333333333333";

  const tables: Record<string, Row[]> = {
    family_members: [
      { id: "fm-a", family_id: "fam-a", user_id: ADULT_A, role: "admin", alias: "بابا", member_kind: "adult", birth_year: 1985, balance: 500, daily_limit: null },
      { id: "fm-k", family_id: "fam-a", user_id: MINOR_U, role: "child", alias: "يوسف", member_kind: "child", birth_year: 2016, balance: 50, daily_limit: null },
      { id: "fm-n1", family_id: "fam-n1", user_id: "u-n1" },
      { id: "fm-n2", family_id: "fam-n2", user_id: "u-n2" },
      { id: "fm-n3", family_id: "fam-n3", user_id: "u-n3" },
    ],
    zad_users: [
      { id: ADULT_A, country: "EG", timezone: "UTC", sleep_bed: "23:00", sleep_wake: "07:00" },
      { id: OPTED_OUT, country: "EG", timezone: "UTC", sleep_bed: "23:00", sleep_wake: "07:00" },
      { id: MINOR_U, country: "EG", timezone: "UTC", sleep_bed: "23:00", sleep_wake: "07:00" },
    ],
    zad_appointments: [],
    zad_relative_care: [],
    zad_attention_sends: [],
    zad_crowd_optouts: [{ user_id: OPTED_OUT }],
    zad_shopping_list: [
      { user_id: ADULT_A, family_id: "fam-a", item_name: "سكر", is_purchased: false },
      { user_id: OPTED_OUT, family_id: null, item_name: "سكر", is_purchased: false },
      { user_id: MINOR_U, family_id: "fam-a", item_name: "سكر", is_purchased: false },
    ],
    zad_inventory: [],
    zad_restock_observations: [
      { country: "EG", item_key: "سكر", store_key: "كارفور", in_stock: true, observed_at: now.toISOString() },
    ],
    zad_crowd_price_index: [
      { item_name: "سكر", store_name: "كارفور", price: 32, user_id: "u-n1", location: "EG", item_category: "grocery", timestamp: now.toISOString() },
      { item_name: "سكر", store_name: "كارفور", price: 34, user_id: "u-n2", location: "EG", item_category: "grocery", timestamp: now.toISOString() },
      { item_name: "سكر", store_name: "كارفور", price: 33, user_id: "u-n3", location: "EG", item_category: "grocery", timestamp: now.toISOString() },
    ],
  };

  const makeSb = () => ({
    from: (table: string) => {
      const filters: Array<(r: Row) => boolean> = [];
      let single = false;
      const b: Record<string, unknown> = {};
      for (const m of ["select", "order", "limit", "gte", "lte", "or", "not", "like"]) b[m] = () => b;
      b.eq = (c: string, v: unknown) => (filters.push((r) => r[c] === v), b);
      b.neq = (c: string, v: unknown) => (filters.push((r) => r[c] !== v), b);
      b.in = (c: string, vs: unknown[]) => (filters.push((r) => vs.includes(r[c])), b);
      b.maybeSingle = () => (single = true, b);
      b.insert = (row: Row) => {
        (tables[table] ??= []).push(row);
        return Promise.resolve({ data: [row], error: null });
      };
      let from = 0, to = Infinity;
      b.range = (a: number, z: number) => (from = a, to = z, b);
      b.then = (ok: (v: unknown) => unknown) => {
        const hit = (tables[table] ?? []).filter((r) => filters.every((f) => f(r)));
        return Promise.resolve({ data: single ? hit[0] ?? null : hit.slice(from, to + 1), error: null }).then(ok);
      };
      return b;
    },
    rpc: (name: string, args: Record<string, unknown> = {}) => {
      if (name === "zad_active_user_ids") return { range: (a: number, z: number) => Promise.resolve({ data: [ADULT_A, OPTED_OUT, MINOR_U].slice(a, z + 1), error: null }) };
      if (name === "zad_is_minor_user") return Promise.resolve({ data: args.p_who === MINOR_U, error: null });
      return Promise.resolve({ data: null, error: null });
    },
  });

  const prev = Deno.env.get("ZAD_CROWD_RESTOCK");
  try {
    // Flag off -> 0 crowd restock pushes
    Deno.env.delete("ZAD_CROWD_RESTOCK");
    assertEquals(crowdRestockEnabled(), false);
    const offPushed: Array<{ uid: string; body: string }> = [];
    // deno-lint-ignore no-explicit-any
    await runFamilyAware(makeSb() as any, async (uid, _t, body) => {
      offPushed.push({ uid, body });
      return "sent";
    }, now);
    assertEquals(offPushed, []);

    // Flag on -> pushes ONLY to ADULT_A (skips OPTED_OUT & MINOR_U)
    Deno.env.set("ZAD_CROWD_RESTOCK", "1");
    assertEquals(crowdRestockEnabled(), true);
    const onPushed: Array<{ uid: string; body: string }> = [];
    // deno-lint-ignore no-explicit-any
    await runFamilyAware(makeSb() as any, async (uid, _t, body) => {
      onPushed.push({ uid, body });
      return "sent";
    }, now);
    assertEquals(onPushed.length, 1);
    assertEquals(onPushed[0].uid, ADULT_A);
    assertStringIncludes(onPushed[0].body, "سكر");
    assertStringIncludes(onPushed[0].body, "كارفور");
  } finally {
    if (prev === undefined) Deno.env.delete("ZAD_CROWD_RESTOCK");
    else Deno.env.set("ZAD_CROWD_RESTOCK", prev);
  }
});
