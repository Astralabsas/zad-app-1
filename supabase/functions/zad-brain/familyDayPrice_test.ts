// Every price in the family day plan has its source and its day, or it is unknown. All names and numbers are made up.
import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { dayLines, type DayNeeds, loadDayNeeds } from "./familyDayNeeds.ts";
import { medicineKey } from "./medicinePrice.ts";

type Row = Record<string, unknown>;
const ME = "11111111-1111-4111-8111-111111111111";
const NOW = Date.parse("2026-12-29T07:00:00Z");
Date.now = () => NOW;
const ago = (days: number) => new Date(NOW - days * 86_400_000).toISOString();

interface House { runout?: Row[]; meds?: Row[]; stock?: string[]; paid?: Array<[string, number, number?, string?]>; web?: Row[]; medWeb?: Row[] }
const web = (name_key: string, price_high: number, more: Row = {}): Row => ({
  country: "EG", currency: "EGP", name_key: name_key.split("|").map(medicineKey).join("|"), store: null, price_high, found_at: ago(3), sources: [{ title: "s", url: "https://www.shop.example/p" }],
  ...more,
});

function fake(h: House, reads: string[]) {
  const paid = h.paid ?? [];
  const tables: Record<string, Row[]> = {
    zad_pharmacy_items: h.meds ?? [],
    zad_purchases: paid.map(([name, price, days], i) => ({ user_id: ME, transaction_id: `p${i}`, created_at: ago(days ?? 17), lines: [{ name, price, quantity: 1 }] })),
    zad_transactions: paid.map(([, , , currency], i) => ({ id: `p${i}`, user_id: ME, currency: currency ?? "EGP" })),
    zad_web_prices: h.web ?? [],
    zad_medicine_prices: h.medWeb ?? [],
  };
  return {
    from: (table: string) => {
      reads.push(table);
      let rows = tables[table] ?? [];
      const b: Record<string, unknown> = {};
      const keep = (f: (r: Row) => boolean) => (rows = rows.filter(f), b);
      for (const m of ["select", "order", "limit", "or", "is", "not", "gte"]) b[m] = () => b;
      b.eq = (c: string, v: unknown) => keep((r) => r[c] === undefined || r[c] === v);
      b.in = (c: string, v: unknown[]) => keep((r) => v.includes(r[c]));
      b.gt = (c: string, v: string) => keep((r) => String(r[c]) > v);
      b.filter = (c: string, _op: string, v: string) => keep((r) => new RegExp(v).test(String(r[c])));
      b.maybeSingle = () => Promise.resolve({ data: null, error: null });
      b.then = (ok: (v: unknown) => unknown) => Promise.resolve({ data: rows, error: null }).then(ok);
      return b;
    },
    rpc: (fn: string) =>
      Promise.resolve({ data: fn === "zad_pantry_runout_for" ? h.runout ?? (h.stock ?? []).map((item_name) => ({ item_id: item_name, item_name, days_left: 1, confidence: "known" })) : null, error: null }),
    // deno-lint-ignore no-explicit-any
  } as any;
}

const load = (h: House, said: Parameters<typeof loadDayNeeds>[1]["said"] = [], reads: string[] = []) =>
  loadDayNeeds(fake(h, reads), {
    userId: ME, familyId: "", day: "2026-12-30", today: "2026-12-29", timeZone: "Africa/Cairo", home: null, currency: "EGP", country: "EG",
    rides: false, said,
  });
const money = (found: DayNeeds, available = 1000) =>
  dayLines({ day: "2026-12-30", me: ME, money: { available, daysLeft: 6, committed: 0, currency: "EGP" }, found, errand: null, tasks: [], assignments: [], rides: [], car: "معاك" })
    .after.join("\n");
const med = (name: string, more: Row = {}): Row => ({ id: name, user_id: ME, name, remaining_quantity: 0, daily_dose_count: 1, units_per_dose: 1, is_private: false, ...more });

Deno.test("said, then paid, then web, each with its source and day", async () => {
  const h: House = { stock: ["لبن"], paid: [["لبن", 40]], web: [web("لبن|كارفور", 45, { store: "كارفور" })] };
  const said = await load(h, [{ kind: "grocery", name: "لبن", price: 50, forPerson: null }]);
  assertEquals([said.needs[0].price, said.needs[0].priceSaid], [50, true]);
  assertStringIncludes(money(await load(h)), "لبن 40 بآخر سعر دفعتوه (12 ديسمبر))، ويفضل 960");
  assertStringIncludes(money(await load({ ...h, paid: [] })), "لبن 45 من كارفور أونلاين (26 ديسمبر))، ويفضل 955");
  assertStringIncludes(money(await load({ ...h, paid: [], web: [web("لبن", 45)] })), "لبن 45 من موقع shop.example (26 ديسمبر)");
});

Deno.test("one read per price table for all the needs, and no search", async () => {
  const reads: string[] = [];
  const found = await load({ stock: ["لبن", "رز", "سكر"], meds: [med("كونكور 5")], web: [web("رز", 90), web("سكر", 40)], medWeb: [web("كونكور 5", 80)] }, [], reads);
  assertEquals(found.needs.map((n) => n.price), [80, 90, 40, null]);
  assertEquals(reads.filter((t) => t.endsWith("_prices")).sort(), ["zad_medicine_prices", "zad_web_prices"]);
});

Deno.test("an old price is unknown: paid after 90 days, web after 7, medicine cache after 30", async () => {
  const found = await load({
    stock: ["لبن"], meds: [med("كونكور 5")], paid: [["لبن", 40, 91], ["كونكور 5", 70, 120]],
    web: [web("لبن", 45, { found_at: ago(8) })], medWeb: [web("كونكور 5", 80, { found_at: ago(31) })],
  });
  assertEquals(found.needs.map((n) => n.price), [null, null]);
  assertStringIncludes(money(found), "ناقصني أعرف: سعر «كونكور 5»، سعر «لبن».");
});

Deno.test("another currency is never used", async () => {
  const found = await load({ stock: ["رز", "لبن"], paid: [["لبن", 6, 5, "SAR"]], web: [web("لبن", 7, { currency: "SAR" }), web("رز", 90)] });
  assertEquals(found.needs.map((n) => [n.name, n.price]), [["رز", 90], ["لبن", null]]);
});

Deno.test("another strength is not this medicine", async () => {
  const h: House = { meds: [med("بنادول اكسترا ٥٠٠")], paid: [["بنادول اكسترا ٦٥", 30]], medWeb: [web("بنادول اكسترا ٦٥", 35)] };
  assertEquals((await load(h)).needs[0].price, null);
  assertEquals((await load({ ...h, medWeb: [web("بنادول اكسترا ٥٠٠", 55)] })).needs[0].price, 55);
});

Deno.test("everyday names that must not match a saved row", async () => {
  const pairs = [
    // Gulf words
    ["حليب", "حليب كامل الدسم"], ["عيش", "خبز"], ["زولية", "زولية صلاة"], ["قهوة عربية", "قهوة"], ["ماي صحة", "ماي"],
    // and others
    ["لبن", "لبن زبادي"], ["رز", "رز 5 كيلو"], ["زيت", "زيت زيتون"], ["جبنة", "جبنة رومي"], ["دواء الضغط", "دواء الضغط"],
  ];
  for (const [need, saved] of pairs) {
    const medicine = need === "دواء الضغط";
    const found = await load(medicine ? { meds: [med(need)], medWeb: [web(saved, 99)] } : { stock: [need], web: [web(saved, 99)] });
    assertEquals(found.needs[0].price, null, `${need} / ${saved}`);
    if (!medicine) assertEquals((await load({ stock: [saved], web: [web(saved, 99)] })).needs[0].price, 99, saved);
  }
});

Deno.test("two prices 25% apart: both are said and the higher one is counted", async () => {
  const higherWeb = money(await load({ stock: ["لبن"], paid: [["لبن", 40]], web: [web("لبن|كارفور", 50, { store: "كارفور" })] }));
  assertStringIncludes(higherWeb, "لبن 50 من كارفور أونلاين (26 ديسمبر، و40 بآخر سعر دفعتوه يوم 12 ديسمبر))، ويفضل 950");
  const higherPaid = money(await load({ stock: ["لبن"], paid: [["لبن", 50]], web: [web("لبن", 40)] }));
  assertStringIncludes(higherPaid, "لبن 50 بآخر سعر دفعتوه (12 ديسمبر، و40 من موقع shop.example يوم 26 ديسمبر)");
  const close = money(await load({ stock: ["لبن"], paid: [["لبن", 40]], web: [web("لبن", 48)] }));
  assertStringIncludes(close, "لبن 40 بآخر سعر دفعتوه (12 ديسمبر))، ويفضل 960");
});

Deno.test("an unknown price is named and never counted", async () => {
  const text = money(await load({ stock: ["رز", "لبن"], web: [web("رز", 90)] }));
  assertStringIncludes(text, "رز 90 من موقع shop.example");
  assertStringIncludes(text, "من غير اللي سعره ناقصني");
  assertStringIncludes(text, "ناقصني أعرف: سعر «لبن».");
});

Deno.test("a hidden medicine and a surprise stay nameless in the money lines, priced or not", async () => {
  const hidden = { is_private: true };
  const priced = money(await load({ meds: [med("كونكور 5", hidden)], stock: ["هدية مفاجأة"], paid: [["كونكور 5", 70], ["هدية مفاجأة", 90]] }), 100);
  assert(!/كونكور|هدية/.test(priced), priced);
  assertStringIncludes(priced, "حاجة للبيت 70 بآخر سعر دفعتوه");
  const unknown = money(await load({ meds: [med("كونكور 5", hidden)] }));
  assert(!unknown.includes("كونكور"), unknown);
});

Deno.test("the total and what is left after it, never written as spent", async () => {
  const text = money(await load({ stock: ["لبن", "رز"], paid: [["لبن", 40]], web: [web("رز", 90)] }), 500);
  assertStringIncludes(text, "والخطة 130 (");
  assertStringIncludes(text, "ويفضل 370");
  assert(!/صرف|اتصرف|دفعت [0-9]/.test(text), text);
});

Deno.test("a said buy that is still in stock past the day is kept and the plan says so; runs out before or only a habit says nothing", async () => {
  const said = [{ kind: "grocery" as const, name: "رز", price: null, forPerson: null }];
  const row = (days_left: number, confidence: string): Row[] => [{ item_id: "r", item_name: "رز", days_left, confidence }];
  const lines = async (runout: Row[]) => {
    const found = await load({ runout }, said);
    return { found, text: dayLines({ day: "2026-12-30", me: ME, money: { available: 1000, daysLeft: 6, committed: 0, currency: "EGP" }, found, errand: null, tasks: [], assignments: [], rides: [], car: "معاك" }).plan.join("\n") };
  };
  const stays = await lines(row(5, "known"));
  assertEquals(stays.found.needs.map((n) => n.name), ["رز"]);
  assertStringIncludes(stays.text, "«رز» لسه موجود في البيت لحد 3 يناير تقريباً");
  assertEquals((await lines(row(1, "known"))).text.includes("لسه موجود"), false);
  assertEquals((await lines(row(5, "prior"))).text.includes("لسه موجود"), false);
});
