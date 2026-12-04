import { assertEquals } from "jsr:@std/assert@1";
import { billComparison, medicineRows, priceRises, stockRows, stapleSuggestion, stockSignals, suggestionsFrom, SUGGESTION_BUDGET } from "./stockSignals.ts";

const NOW = Date.UTC(2026, 11, 2, 12);
const day = (back: number) => new Date(NOW - back * 86_400_000).toISOString();

Deno.test("stock: empty is out, an overdue cycle is soon, a fresh item is not listed; the source carries the numbers", () => {
  const rows = stockRows(
    [
      { item_name: "لبن", quantity: 1 },
      { item_name: "عيش", quantity: 0 },
      { item_name: "رز", quantity: 5 },
      { item_name: "شوكولاتة", quantity: 2, restock_mode: "occasional" },
    ],
    [
      // لبن: شراه كل ٤ أيام وآخر مرة من ٤ أيام (٣ أيام شرا مختلفة)
      { item_name: "لبن", observed_at: day(12) }, { item_name: "لبن", observed_at: day(8) }, { item_name: "لبن", observed_at: day(4) },
      { item_name: "رز", observed_at: day(1) },
    ],
    NOW,
  );
  assertEquals(rows.map((r) => [r.name, r.status]), [["عيش", "out"], ["لبن", "soon"]]);
  assertEquals(rows[1].necessity, "essential"); // ٣ أيام شرا ودورة ≤ ١٤
  assertEquals(rows[1].source.includes("٤ يوم") && rows[1].source.includes("٣ مرات شرا"), true, rows[1].source);
});

Deno.test("stock: necessity is the household's own choice first (staple), occasional items are never listed as short", () => {
  const rows = stockRows([{ item_name: "رز", quantity: 0, restock_mode: "staple" }, { item_name: "عصير", quantity: 0, restock_mode: "occasional" }], [], NOW);
  assertEquals(rows.map((r) => [r.name, r.necessity]), [["رز", "essential"]]);
});

Deno.test("medicine is by dose and duration: stock / (doses x units); as-needed gets no forecast", () => {
  const rows = medicineRows([
    { name: "دوا سكر", remaining_quantity: 5, daily_dose_count: 2, units_per_dose: 1 }, // ٢ يوم كاملين ← soon
    { name: "دوا ضغط", remaining_quantity: 18, daily_dose_count: 1, units_per_dose: 2 }, // ٩ يوم ← ok، مش بيتعرض
    { name: "مضاد", remaining_quantity: 19, daily_dose_count: 3, units_per_dose: 1 }, // ٦ أيام ← reorder
    { name: "مسكن", remaining_quantity: 8, daily_dose_count: null },
    { name: "خلصان", remaining_quantity: 0, daily_dose_count: 1, units_per_dose: 1 },
  ], "2026-12-02");
  assertEquals(rows.map((r) => [r.name, r.status, r.days_left]), [
    ["خلصان", "out", 0], ["دوا سكر", "soon", 2], ["مضاد", "reorder", 6], ["مسكن", "as_needed", null],
  ]);
  assertEquals(rows[1].source, "٥ وحدة ÷ ٢ في اليوم (جرعات اليوم × وحدات الجرعة)");
});

Deno.test("price rises: median of the last 14 days vs the 15-60 days before, 3 observations each side, at least 10 percent", () => {
  const p = (name: string, price: number, back: number) => ({ item_name: name, price, timestamp: day(back) });
  const rows = priceRises([
    ...[1, 3, 5].map((b) => p("زيت", 70, b)), ...[20, 30, 40].map((b) => p("زيت", 50, b)), // +40%
    ...[1, 3, 5].map((b) => p("سكر", 31, b)), ...[20, 30, 40].map((b) => p("سكر", 30, b)), // +3% ← لأ
    ...[1, 2].map((b) => p("رز", 90, b)), ...[20, 30, 40].map((b) => p("رز", 50, b)), // ملاحظتين بس ← لأ
    p("بيض", 100, 90), // أقدم من ٦٠ يوم ← بره
  ], NOW);
  assertEquals(rows.map((r) => [r.item, r.pct, r.recent, r.before, r.recent_n, r.before_n]), [["زيت", 40, 70, 50, 3, 3]]);
});

Deno.test("bills: this month against the same month last year, actual numbers only; no last year says null, not a guess", () => {
  const t = (title: string, amount: number, back: number) => ({
    amount, is_expense: true, txn_kind: "expense", category: "فواتير", title, merchant_name: null, currency: "EGP", created_at: day(back),
  });
  const rows = billComparison([
    t("فاتورة كهرباء", 300, 3), t("فاتورة كهرباء", 200, 3 + 365),
    t("فاتورة غاز", 80, 3),
    t("فاتورة نت", 100, 200), // مش الشهر ده ولا اللي فات
  ], { thisMonth: "2026-12", timeZone: "Africa/Cairo", currency: "EGP" });
  assertEquals(rows.map((r) => [r.label, r.amount, r.last_year, r.pct_vs_last_year]), [["الغاز", 80, null, null], ["الكهربا", 300, 200, 50]]);
});

Deno.test("suggestions: the attention budget caps non-critical ones, critical medicine never spends it", () => {
  const stock = ["أ", "ب", "ج", "د", "هـ"].map((name, i) => ({ name, status: (i === 0 ? "out" : "soon") as "out" | "soon", necessity: (i < 2 ? "essential" : "regular") as "essential" | "regular", source: "" }));
  const medicine = [{ name: "دوا سكر", status: "out" as const, days_left: 0, source: "" }, { name: "مسكن", status: "as_needed" as const, days_left: null, source: "" }];
  const r = suggestionsFrom(stock, medicine);
  assertEquals(r.shown.length, SUGGESTION_BUDGET + 1); // ٣ من الميزانية + الدوا الحرج
  assertEquals(r.shown[0].name, "دوا سكر");
  assertEquals(r.shown.map((s) => s.name).sort(), ["أ", "ب", "ج", "دوا سكر"].sort());
  assertEquals(r.deferred, 2);
  assertEquals(suggestionsFrom([], []), { shown: [], deferred: 0 });
});

Deno.test("a minor gets nothing (403) and nothing is read", async () => {
  let reads = 0;
  const sb = {
    rpc: (fn: string) => Promise.resolve(fn === "zad_is_minor_user" ? { data: true, error: null } : { data: null, error: null }),
    from: () => { reads++; throw new Error("must not read"); },
  };
  const out = await stockSignals(sb as never, "u1", new Date(NOW));
  assertEquals([out.status, out.body.reason, reads], [403, "not_allowed", 0]);
});

Deno.test("an unknown minor check fails closed", async () => {
  const sb = { rpc: () => Promise.resolve({ data: null, error: { message: "x" } }), from: () => { throw new Error("must not read"); } };
  assertEquals((await stockSignals(sb as never, "u1", new Date(NOW))).status, 403);
});

const staple = (item: string, back: number, cycle = 7, confidence = 100) => ({ key: item, item, cycle_days: cycle, confidence_pct: confidence, last_bought: day(back).slice(0, 10) });

Deno.test("staple: exactly one, the surest then the most overdue, with its why", () => {
  const s = stapleSuggestion([staple("رز", 20, 7, 50), staple("لبن", 8), staple("عيش", 12)], [], [], [], [], NOW);
  assertEquals(s, { id: "staple:عيش", name: "عيش", reason: "soon", essential: false, staple: true, source: "بتشتريه كل ٧ يوم تقريباً، وآخر مرة من ١٢ يوم" });
});

Deno.test("staple: nothing when not due, in stock, on the list, already suggested, or bought since", () => {
  const due = [staple("لبن", 8)];
  assertEquals(stapleSuggestion([staple("لبن", 2)], [], [], [], [], NOW), null);
  assertEquals(stapleSuggestion(due, [{ item_name: "لبن", quantity: 1 }], [], [], [], NOW), null);
  assertEquals(stapleSuggestion(due, [], ["لَبن "], [], [], NOW), null);
  assertEquals(stapleSuggestion(due, [], [], [{ name: "لبن", status: "out", necessity: "regular", source: "" }], [], NOW), null);
  assertEquals(stapleSuggestion(due, [], [], [], [{ item_name: "لبن", observed_at: day(1) }], NOW), null);
  assertEquals(stapleSuggestion(due, [{ item_name: "لبن", quantity: 0 }], [], [], [], NOW)?.name, "لبن");
});

Deno.test("staple: goes through the same attention budget", () => {
  const stock = ["أ", "ب", "ج"].map((name) => ({ name, status: "out" as const, necessity: "essential" as const, source: "" }));
  const one = stapleSuggestion([staple("لبن", 8)], [], [], stock, [], NOW);
  const full = suggestionsFrom(stock, [], SUGGESTION_BUDGET, one);
  assertEquals([full.shown.some((s) => s.staple), full.deferred], [false, 1]);
  assertEquals(suggestionsFrom([], [], SUGGESTION_BUDGET, one).shown.map((s) => [s.name, s.staple]), [["لبن", true]]);
});

/** PostgREST على قد الدالة: كل جدول بيرجّع صفوفه، وأي فلتر بيتجاهل. */
const tables = (rows: Record<string, unknown[]>, broken: string[] = []) => ({
  rpc: (fn: string) => Promise.resolve({ data: fn === "zad_is_minor_user" ? false : null, error: null }),
  from: (name: string) => {
    const result = broken.includes(name) ? { data: null, error: { message: "x" } } : { data: rows[name] ?? [], error: null };
    // deno-lint-ignore no-explicit-any
    const q: any = new Proxy({}, {
      get: (_t, prop) =>
        prop === "then"
          ? (ok: (v: unknown) => unknown) => Promise.resolve(result).then(ok)
          : prop === "maybeSingle"
          ? () => Promise.resolve({ data: null, error: null })
          : () => q,
    });
    return q;
  },
});

Deno.test("staple: wired into stock_signals; an unreadable list means no staple offer", async () => {
  const rows = { zad_my_staples: [staple("لبن", 8)] };
  const out = await stockSignals(tables(rows) as never, "u1", new Date(NOW));
  assertEquals((out.body.suggestions as Array<{ name: string; staple?: boolean }>).map((s) => [s.name, s.staple]), [["لبن", true]]);
  const blind = await stockSignals(tables(rows, ["zad_shopping_list"]) as never, "u1", new Date(NOW));
  assertEquals([blind.status, blind.body.suggestions], [200, []]);
});
