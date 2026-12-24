// «اشتريت دوا الضغط لماما بـ 120», the TypeScript half of supabase/sql/tests/one_purchase_story_test.sql: which medicine,
// whose, how many tablets, who is told, and the one question when any of that is not known.
import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { runTool } from "./index.ts";
import { boughtNote, medicinePurchase, tabletsBought } from "./medicinePurchase.ts";
import { toolPurchaseLines } from "./purchaseDoor.ts";
import { freshContext } from "./validators.ts";

const SON = "11111111-1111-1111-1111-111111111111";
const MOM = "22222222-2222-2222-2222-222222222222";
const PRESSURE = "aaaaaaaa-0000-4000-8000-000000000001";
const SUGAR = "aaaaaaaa-0000-4000-8000-000000000002";

type Row = Record<string, unknown>;

/** Records what the tool sends to the door; reads answer from `tables`, the money door answers like the real one. */
function fakeSb(tables: Record<string, Row[]>, restocked = 1) {
  const intents: Row[] = [];
  const inserts: Array<{ table: string; row: Row }> = [];
  const builder = (table: string) => {
    const filters: Array<(r: Row) => boolean> = [];
    let single = false;
    const b: Record<string, unknown> = {};
    for (const m of ["select", "order", "limit", "gte", "lte", "or", "is", "upsert", "update"]) b[m] = () => b;
    b.eq = (c: string, v: unknown) => (filters.push((r) => r[c] === v), b);
    b.neq = (c: string, v: unknown) => (filters.push((r) => r[c] !== v), b);
    b.in = (c: string, vs: unknown[]) => (filters.push((r) => vs.includes(r[c])), b);
    b.maybeSingle = b.single = () => (single = true, b);
    b.insert = (row: Row | Row[]) => {
      for (const r of Array.isArray(row) ? row : [row]) inserts.push({ table, row: r });
      return b;
    };
    b.then = (ok: (v: unknown) => unknown) => {
      const all = (tables[table] ?? []).filter((r) => filters.every((f) => f(r)));
      return ok({ data: single ? all[0] ?? null : all, error: null });
    };
    return b;
  };
  const sb = {
    from: builder,
    rpc: (name: string, args: Record<string, unknown>) => {
      if (name === "zad_family_share_granted") return Promise.resolve({ data: true, error: null });
      if (name !== "zad_commit_intent") return Promise.resolve({ data: null, error: null });
      const it = args.p_intent as Row;
      intents.push(it);
      const after = it.kind === "money.purchase"
        ? { ok: true, status: "recorded", transaction_id: "t1", pharmacy: { restocked }, pantry: {}, skipped: [] }
        : { id: "row" };
      return Promise.resolve({ data: { ok: true, duplicate: false, row_id: "t1", after, payload: { after } }, error: null });
    },
  };
  return { sb, intents, inserts };
}

const PACK = [{ item_id: PRESSURE, quantity: 30 }, { item_id: SUGAR, quantity: 60 }];
const medicine = (id: string, name: string, more: Row = {}) =>
  ({ id, user_id: MOM, name, unit: "قرص", remaining_quantity: 4, for_person: null, is_private: false, ...more });

/** The son's house: mum has an account and lets him follow her medicines. */
const home = (medicines: Row[] = [medicine(PRESSURE, "دوا الضغط")], restocks: Row[] = PACK) => ({
  family_members: [{ family_id: "f", user_id: SON, alias: "رب الأسرة" }, { family_id: "f", user_id: MOM, alias: "ماما" }],
  zad_family_shares: [{ viewer_id: SON, owner_id: MOM, scope: "medicines", status: "granted" }],
  zad_customer_profile: [{ user_id: SON, household_role: "son" }, { user_id: MOM, household_role: "mother" }],
  zad_pharmacy_items: medicines,
  zad_pharmacy_restocks: restocks,
});

const said = (more: Row = {}) => ({
  amount: 120, txn_kind: "expense", title: "دوا الضغط لماما", category: "الرعاية الصحية", for_person: "ماما",
  lines: [{ name: "دوا الضغط", to: "pharmacy" }], ...more,
});
// deno-lint-ignore no-explicit-any
const find = (tables: Record<string, Row[]>, input: Row) => medicinePurchase(fakeSb(tables).sb as any, SON, input);
const run = (sb: unknown, input: Row) =>
  // deno-lint-ignore no-explicit-any
  runTool(sb as any, SON, "log_transaction", input, {}, freshContext(SON), { source: "app", runId: null } as any);

Deno.test("story: the door is told which medicine of mum's and a whole pack, and mum is told", async () => {
  const { sb, intents, inserts } = fakeSb(home());
  const reply = await run(sb, said());
  const bought = (intents.find((i) => i.kind === "money.purchase")?.payload as { purchase: Row }).purchase;
  assertEquals(bought.lines, [{ name: "دوا الضغط", quantity: 30, unit: "قرص", to: "pharmacy", item_id: PRESSURE }]);
  assertStringIncludes(String(reply), "«دوا الضغط» عند ماما بقى 34 قرص");
  const told = inserts.filter((i) => i.table === "app_notifications");
  assertEquals(told.map((i) => i.row.user_id), [MOM]);
  assertEquals(told[0].row.title, "دواك وصل");
});

Deno.test("story: what the door did not add is not announced", async () => {
  const { sb, inserts } = fakeSb(home(), 0);
  const reply = await run(sb, said());
  assert(!String(reply).includes("بقى 34"), String(reply));
  assertEquals(inserts.filter((i) => i.table === "app_notifications"), []);
});

Deno.test("story: no line, no name said: the title alone finds mum's medicine and says whose it is", async () => {
  const rx = await find(home(), said({ lines: undefined, for_person: undefined, title: "دوا الضغط" }));
  assertEquals(toolPurchaseLines(rx.input.lines).map((l) => [l.item_id, l.quantity]), [[PRESSURE, 30]]);
  assertEquals(rx.input.for_person, "ماما");
  assertEquals(boughtNote(rx.bought), "\n«دوا الضغط» عند ماما بقى 34 قرص");
});

Deno.test("story: the confirmed card resolves to the same row and the same tablets", async () => {
  const card = await find(home(), said());
  assertEquals((await find(home(), card.input)).input, card.input);
});

Deno.test("story: one question when the pack or the medicine is not known, and nothing private in it", async () => {
  assertEquals((await find(home(undefined, []), said())).ask, "العلبة من «دوا الضغط» فيها كام قرص؟");
  const two = [medicine(PRESSURE, "كونكور"), medicine(SUGAR, "جلوكوفاج"), medicine("p", "دوا خاص", { is_private: true })];
  const which = await find(home(two), said({ lines: [{ name: "الدوا", to: "pharmacy" }] }));
  assertEquals(which.ask, "أنهي دوا بالظبط: كونكور ولا جلوكوفاج؟");
  const unknown = await find(home(two), said());
  assertStringIncludes(unknown.ask ?? "", "مش متسجل في أدوية ماما");
  assert(!JSON.stringify([which, unknown]).includes("دوا خاص"), "a private medicine was named");
});

Deno.test("story: what is not a medicine purchase is left exactly as it was", async () => {
  for (const input of [
    said({ title: "لبن", lines: [{ name: "لبن", to: "pantry" }] }), said({ title: "بنزين", lines: undefined }),
    said({ occurred_on: "2026-12-01" }), said({ txn_kind: "income", lines: undefined }),
  ]) assertEquals((await find(home(), input)).input === input, true, JSON.stringify(input));
  // A new medicine for the buyer: the door adds it, as before.
  const own = said({ for_person: undefined, title: "بنادول", lines: [{ name: "بنادول", to: "pharmacy" }] });
  assertEquals((await find(home(), own)).input.lines, own.lines);
});

Deno.test("story: tablets: as said, packs by the last pack, strips always asked, bottles counted as bottles", () => {
  assertEquals(tabletsBought({ quantity: 20, unit: "قرص" }, "قرص", 30), 20);
  assertEquals(tabletsBought({ quantity: 2, unit: "علبة" }, "قرص", 30), 60);
  assertEquals(tabletsBought({}, null, 30), 30);
  assertEquals(tabletsBought({ quantity: 1, unit: "علبة" }, "قرص", null), null);
  assertEquals(tabletsBought({ quantity: 2, unit: "شريط" }, "قرص", 30), null);
  assertEquals(tabletsBought({ quantity: 2, unit: "زجاجة" }, "زجاجة", null), 2);
});
