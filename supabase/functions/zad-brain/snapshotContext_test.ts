import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { buildChatSystemPrompt, buildSnapshot, promptSnapshot } from "./index.ts";
import { buildFamilySnapshot } from "./snapshotFamily.ts";

type Row = Record<string, unknown>;

const ME = "11111111-1111-1111-1111-111111111111";
const MONY = "22222222-2222-2222-2222-222222222222";
const BROTHER = "33333333-3333-3333-3333-333333333333";

function fakeSb(tables: Record<string, Row[]>, rpcs: Record<string, unknown> = {}) {
  const builder = (table: string) => {
    const filters: Array<(r: Row) => boolean> = [];
    let selectedCols: string[] | null = null;
    let single = false;
    const b: Record<string, unknown> = {};
    b.select = (s: string, opts?: { count?: string; head?: boolean }) => {
      if (!opts?.head && s && s !== "*") {
        selectedCols = s.split(",").map((c) => c.trim().split(":")[0].replace(/\(.*\)$/, ""));
      }
      return b;
    };
    b.eq = (c: string, v: unknown) => (filters.push((r) => r[c] === v), b);
    b.neq = (c: string, v: unknown) => (filters.push((r) => r[c] !== v), b);
    b.is = (c: string, v: unknown) => (filters.push((r) => (v === null ? r[c] == null : r[c] === v)), b);
    b.in = (c: string, vs: unknown[]) => (filters.push((r) => vs.includes(r[c])), b);
    for (const m of ["order", "limit", "gt", "gte", "lt", "lte", "or", "not", "like", "ilike", "contains"]) b[m] = () => b;
    b.maybeSingle = () => (single = true, b);
    b.single = () => (single = true, b);
    b.upsert = () => b;
    b.then = (ok: (v: unknown) => unknown) => {
      const matched = (tables[table] ?? []).filter((r) => filters.every((f) => f(r)));
      const projected = selectedCols
        ? matched.map((r) => Object.fromEntries(selectedCols!.map((c) => [c, r[c]])))
        : matched;
      return Promise.resolve({
        data: single ? projected[0] ?? null : projected,
        count: matched.length,
        error: null,
      }).then(ok);
    };
    return b;
  };
  return {
    from: (table: string) => builder(table),
    rpc: (name: string) => Promise.resolve({ data: rpcs[name] ?? null, error: null }),
    // deno-lint-ignore no-explicit-any
  } as any;
}

function makeFamilyTables(): Record<string, Row[]> {
  return {
    zad_users: [{ id: ME, country: "EG", currency: "EGP", gender: "male", name: "ميرو" }],
    zad_customer_profile: [{ user_id: ME, preferred_name: "ميرو", gender: "male", household_role: "son" }],
    family_members: [
      { id: "fm-me", family_id: "fam-1", is_home: true, user_id: ME, role: "admin", alias: "ميرو", balance: 500, savings_goal: 1000, last_seen_at: null },
      { id: "fm-mony", family_id: "fam-1", is_home: true, user_id: MONY, role: "member", alias: "موني", balance: 9876, savings_goal: 4321, last_seen_at: null },
      { id: "fm-bro", family_id: "fam-1", is_home: true, user_id: BROTHER, role: "member", alias: "كريم", balance: 8888, savings_goal: 7777, last_seen_at: null },
    ],
    family_tasbiha: [
      { family_id: "fam-1", user_id: ME, tree_name: "شجرتي", level: 2, score: 10, total_clicks: 5, streak_days: 1, is_mature: false },
      { family_id: "fam-1", user_id: MONY, tree_name: "شجرة_موني_الخاصة", level: 5, score: 99, total_clicks: 50, streak_days: 7, is_mature: true },
    ],
    zad_household_members: [
      { id: "hm-me", user_id: ME, display_name: "ميرو", kind: "self", relation: null, birth_year: 1995, linked_user_id: ME, person_id: "p-me", family_member_id: "fm-me", archived_at: null },
      { id: "hm-mony", user_id: ME, display_name: "موني", kind: "adult", relation: "mother", birth_year: 1966, linked_user_id: MONY, person_id: "p-mony", family_member_id: "fm-mony", archived_at: null },
      { id: "hm-arch", user_id: ME, display_name: "فرد سابق", kind: "adult", relation: null, birth_year: null, linked_user_id: null, person_id: null, family_member_id: null, archived_at: "2026-01-01T00:00:00Z" },
    ],
    zad_persons: [
      { id: "p-me", household_id: "fam-1", display_name: "ميرو", kind: "adult", birth_year: 1995, linked_user_id: ME, archived_at: null },
      { id: "p-mony", household_id: "fam-1", display_name: "موني", kind: "adult", birth_year: 1966, linked_user_id: MONY, archived_at: null },
    ],
    zad_person_relations: [
      { viewer_person_id: "p-me", person_id: "p-mony", relation: "mother", label: "الأم", source: "user" },
    ],
    zad_family_shares: [
      { family_id: "fam-1", owner_id: MONY, viewer_id: ME, scope: "medicines", status: "granted" },
      // Brother did NOT grant medicines scope (pending) -> must NOT appear in snapshot
      { family_id: "fam-1", owner_id: BROTHER, viewer_id: ME, scope: "medicines", status: "pending" },
    ],
    zad_pharmacy_items: [
      { id: "med-me", user_id: ME, name: "Panadol", dosage: "500mg", for_person: null, dose_times: "09:00", remaining_quantity: 10, daily_dose_count: 1, units_per_dose: 1 },
      { id: "med-mony", user_id: MONY, name: "Concor", dosage: "5mg", for_person: null, dose_times: "08:00", remaining_quantity: 20, daily_dose_count: 1, units_per_dose: 1 },
      { id: "med-bro", user_id: BROTHER, name: "SecretMed", dosage: "10mg", for_person: null, dose_times: "20:00", remaining_quantity: 5, daily_dose_count: 1, units_per_dose: 1 },
    ],
  };
}

Deno.test("buildFamilySnapshot & buildSnapshot load full household_members, relations, member_id/user_id, and shared meds with privacy preserved", async () => {
  const sb = fakeSb(makeFamilyTables(), {
    zad_budget_state: { currency: "EGP", country: "EG", timezone: "Africa/Cairo", spent: 100 },
  });

  const famOut = await buildFamilySnapshot(
    sb,
    ME,
    { data: { family_id: "fam-1", role: "admin", alias: "ميرو", balance: 500, savings_goal: 1000 } },
    [],
    {},
  );
  assertEquals(famOut.householdMembers.map((h) => h.name), ["ميرو", "موني"]);
  assertEquals(famOut.householdMembers[1].relation, "mother");
  assertEquals(famOut.householdMembers[1].birth_year, 1966);
  assertEquals(famOut.relations.length, 1);
  assertEquals(famOut.relations[0].name, "موني");
  assertEquals(famOut.relations[0].relation, "mother");
  assertEquals(famOut.relations[0].label, "الأم");
  // Karim did not share his medicines: named as not shared (so Zad never says «nothing is recorded»); Mony shared.
  assertEquals(famOut.medicinesNotShared, ["كريم"]);

  const snap = await buildSnapshot(sb, ME);
  const json = JSON.stringify(snap);
  // Privacy: never leak other members' balance, savings_goal, tasbiha, or unconsented meds
  for (const leak of ["9876", "4321", "8888", "7777", "شجرة_موني_الخاصة", "SecretMed"]) {
    assert(!json.includes(leak), `Snapshot leaked private field: ${leak}`);
  }

  // family.members exposes member_id and user_id safely
  const monyMember = snap.family!.members.find((m) => m.user_id === MONY);
  assertEquals(monyMember?.member_id, "fm-mony");
  assertEquals(monyMember?.alias, "موني");

  // household_members and relations present in snapshot
  assertEquals(snap.household_members.length, 2);
  assertEquals(snap.relations[0].name, "موني");
  assertEquals(snap.relations[0].relation, "mother");

  // Shared consenting meds (Mony's Concor) appear in both medicines and pinned_facts.medicines
  const monyConcor = snap.medicines.find((m) => m.name === "Concor");
  assert(monyConcor, "Mony's Concor must be loaded into snap.medicines");
  assertEquals((monyConcor as { owner_name?: string }).owner_name, "موني");
  assertEquals((monyConcor as { member_id?: string }).member_id, "fm-mony");
  assert(snap.pinned_facts.medicines.some((m) => m.name === "Concor" && m.for_person === "موني"));

  // promptSnapshot keeps family, household_members, relations, and medicines for pharmacy/family
  const scoped = promptSnapshot(snap, { specialist: "pharmacy" });
  assert(Array.isArray(scoped.household_members));
  assert(Array.isArray(scoped.relations));
  assert(Array.isArray(scoped.medicines));
  assertEquals(scoped.family_medicines_not_shared, ["كريم"]);
  assertEquals(promptSnapshot(snap, { specialist: "finance" }).family_medicines_not_shared, undefined);
  assertStringIncludes(buildChatSystemPrompt(snap, false, new Set<string>()), "ماشاركش أدويته");
});

Deno.test("Telegram and App turns receive identical family/household/relations/meds context and prompt rule", async () => {
  const sb = fakeSb(makeFamilyTables(), {
    zad_budget_state: { currency: "EGP", country: "EG", timezone: "Africa/Cairo", spent: 100 },
  });
  // Both channels call buildSnapshot(sb, userId) and buildChatSystemPrompt(snap) without inspecting source
  // Offline: a live weather call that answered only one of the two snapshots failed CI and skipped the deploy.
  const realFetch = globalThis.fetch;
  globalThis.fetch = () => Promise.reject(new Error("offline test"));
  let appSnap, tgSnap;
  try {
    appSnap = await buildSnapshot(sb, ME);
    tgSnap = await buildSnapshot(sb, ME);
  } finally {
    globalThis.fetch = realFetch;
  }
  assertEquals(tgSnap.family, appSnap.family);
  assertEquals(tgSnap.household_members, appSnap.household_members);
  assertEquals(tgSnap.relations, appSnap.relations);
  assertEquals(tgSnap.medicines, appSnap.medicines);

  const tools = new Set(["update_pharmacy_item", "add_pharmacy_item", "add_household_person"]);
  const appPrompt = buildChatSystemPrompt(appSnap, false, tools);
  const tgPrompt = buildChatSystemPrompt(tgSnap, false, tools);
  assertEquals(tgPrompt, appPrompt);
  assertStringIncludes(appPrompt, "family.members");
  assertStringIncludes(appPrompt, "household_members");
  assertStringIncludes(appPrompt, "relations");
  assertStringIncludes(appPrompt, "add_household_person");
  assertStringIncludes(appPrompt, "birth_year");
});

Deno.test("pharmacy_added: أدوية اتضافت من قريب ومعاها دفعة الصيدلية في نفس اليوم، لكل الوكلاء", async () => {
  const at = new Date(Date.now() - 86_400_000).toISOString();
  const tables = makeFamilyTables();
  tables.zad_pharmacy_items.push({ id: "med-new", user_id: ME, name: "Panadol Extra 24 Tabs", created_at: at });
  tables.zad_transactions = [
    { id: "t1", user_id: ME, amount: 225, is_expense: true, txn_kind: "expense", category: "الرعاية الصحية", merchant_name: "Nile pharma", created_at: at },
    { id: "t2", user_id: ME, amount: 90, is_expense: true, txn_kind: "expense", category: "مطاعم", merchant_name: "Cafe", created_at: at },
  ];
  const sb = fakeSb(tables, { zad_budget_state: { currency: "EGP", country: "EG", timezone: "Africa/Cairo" } });
  const snap = await buildSnapshot(sb, ME);
  for (const specialist of ["finance", "pharmacy"]) {
    // deno-lint-ignore no-explicit-any
    const added = (promptSnapshot(snap, { specialist }) as any).pharmacy_added;
    assertEquals(added.days.length, 1, specialist);
    assertEquals(added.days[0].names, ["Panadol Extra 24 Tabs"]);
    assertEquals(added.days[0].paid_that_day, [{ amount: 225, merchant: "Nile pharma" }]);
  }
});
