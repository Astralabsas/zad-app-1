import { assert, assertEquals, assertMatch } from "jsr:@std/assert";
import { inDialect } from "../_shared/gulfWording.ts";
import { cardCandidates, type CardFacts, dailyCards, gotWorse, runDailyCards, solvedKeys } from "./dailyCards.ts";
import { type StaffInput, staffNotes } from "./staff.ts";
import { freshContext, validateTool } from "./validators.ts";

const today = new Date().toISOString().slice(0, 10);
const NOW = Date.parse(`${today}T06:00:00Z`);

function snapshot(over: Record<string, unknown> = {}) {
  return {
    currency: "EGP",
    now_local: { date: today, time_zone: "UTC" },
    available: -500,
    rescue: {
      shortfall: 700,
      uncovered: [{ name: "الإيجار", due: "2099-01-05" }],
      payNow: [{ name: "الكهربا" }],
      defer: [],
    },
    cycle: { cycle_start: "2026-12-01", days_left: 9 },
    upcoming: [{ type: "medication_low", name: "دوا الضغط" }],
    dismissed_keys: [] as string[],
    obligation_detection: {
      needs_ask: true,
      title: "النت",
      amount: 350,
      due_day: 5,
      dedupe_key: "obligation_confirm_abc123",
    },
    cycle_detection: { needs_ask: false, suggested_day: null, dedupe_key: null },
    cash_reconciliation: { key: "cash_reconciliation_2026w52", cash_on_hand: 900, needs_ask: true, dismissed_count: 0 },
    ...over,
  };
}

const medicine = (name: string, left: number) => ({
  name,
  remaining_quantity: left,
  is_recurring: true,
  daily_dose_count: 2,
  units_per_dose: 1,
});

const input: StaffInput = {
  pantry: [],
  shopping: [{ item_name: "منظف", is_purchased: false, created_at: "2020-01-01T00:00:00Z" }],
  pharmacy: [],
  monthlyLimit: null,
  transactionDates: [],
  hasPushToken: false,
  hasTelegram: false,
  pendingShareRequests: [],
  familyMembers: null,
  myOpenChores: [],
};
const notes = () => staffNotes(input, new Date(NOW));
const facts: CardFacts = { medicines: [medicine("دوا الضغط", 0)], bills: [{ title: "قسط الغسالة", amount: 1400, due_date: today }] };
const keys = (cards: Array<{ input: { dedupe_key: string } }>) => cards.map((c) => c.input.dedupe_key);

Deno.test("money, medicine, bill, question and notes come in order with their numbers", () => {
  const all = cardCandidates(snapshot(), notes(), false, facts);
  assertMatch(all[0].input.dedupe_key, /^money_short_[0-9a-f]{12}$/);
  assertMatch(all[0].input.body, /ناقص 700 جنيه.*الإيجار.*قبل 5 يناير.*«الكهربا»/);
  assertMatch(all[1].input.dedupe_key, /^medication_low_[0-9a-f]{12}$/);
  assertMatch(all[1].input.body, /خلص حسب المتسجل/);
  assertMatch(all[2].input.body, /قسط الغسالة.*: 1,400 جنيه/);
  assertEquals(all[2].input.valid_until, today);
  assertEquals(all[3].tool, "ask_user");
  assertMatch(all[3].input.body, /النت.*350 جنيه.*يوم 5/);
  assert(all.length > 4);
});

Deno.test("medicine with three days left, and one with more does not show", () => {
  const all = cardCandidates(snapshot({ available: 100, rescue: null }), [], false, {
    medicines: [medicine("أ", 6), medicine("ب", 20)],
  });
  const meds = all.filter((c) => c.input.dedupe_key.startsWith("medication_low_"));
  assertEquals(meds.length, 1);
  assertMatch(meds[0].input.body, /حوالي 3 أيام/);
});

Deno.test("money below zero without a rescue plan", () => {
  const [card] = cardCandidates(snapshot({ rescue: null }), [], false);
  assertMatch(card.input.body, /ناقص 500 جنيه.*9 أيام/);
  // Refusing this month's card does not silence next month's.
  const later = snapshot({ rescue: null, dismissed_keys: [card.input.dedupe_key], cycle: { cycle_start: "2027-01-01", days_left: 9 } });
  assertMatch(cardCandidates(later, [], false)[0].input.dedupe_key, /^money_negative_/);
});

Deno.test("the same facts on the next day give the same keys, and a new month says the medicine again", () => {
  // Fixed dates: from today this failed on the last day of every month.
  const keysOn = (date: string) =>
    keys(cardCandidates(snapshot({ now_local: { date, time_zone: "UTC" } }), staffNotes(input, new Date(`${date}T06:00:00Z`)), false, facts));
  assertEquals(keysOn("2026-12-11"), keysOn("2026-12-10"));
  const medicineOn = (date: string) => keysOn(date).find((k) => k.startsWith("medication_low_"));
  assert(medicineOn("2027-01-01") !== medicineOn("2026-12-31"));
});

Deno.test("at most three cards, one question among them", () => {
  assertEquals(dailyCards(snapshot(), notes(), false, facts, [], NOW).length, 3);
  const quiet = dailyCards(snapshot({ available: 100, rescue: null }), notes(), false, {}, [], NOW);
  assertEquals(quiet.length, 3);
  assertEquals(quiet.filter((c) => c.tool === "ask_user").length, 1);
});

Deno.test("a child gets no money cards", () => {
  const all = cardCandidates(snapshot(), notes(), true, facts);
  assert(all.every((c) => c.tool === "emit_insight"));
  assert(all.every((c) => !/^(money|bill|month|bank|subs|obligation|cash)/.test(c.input.dedupe_key)));
  assert(all.some((c) => c.input.dedupe_key.startsWith("medication_low_")));
});

Deno.test("nothing to say gives an empty list", () => {
  const calm = snapshot({ available: 100, rescue: null, obligation_detection: null, cash_reconciliation: null });
  assertEquals(dailyCards(calm, [], false, {}, [], NOW), []);
});

Deno.test("a card said in the last week stays quiet unless the news got worse", () => {
  const first = cardCandidates(snapshot({ rescue: null }), [], false)[0];
  const past = [{ dedupe_key: first.input.dedupe_key, body: first.input.body, updated_at: new Date(NOW - 86_400_000).toISOString() }];
  const calm = { rescue: null, obligation_detection: null, cash_reconciliation: null };
  assertEquals(dailyCards(snapshot(calm), [], false, {}, past, NOW), []);
  assertEquals(dailyCards(snapshot({ ...calm, available: -1900 }), [], false, {}, past, NOW).length, 1);
  assertEquals(dailyCards(snapshot(calm), [], false, {}, [{ ...past[0], expires_at: "1970-01-01T00:00:00+00:00" }], NOW).length, 1);
  assertEquals(dailyCards(snapshot(calm), [], false, {}, past, NOW + 8 * 86_400_000).length, 1);
  const low = cardCandidates(snapshot(calm), [], true, { medicines: [medicine("أ", 4)] })[0].input;
  const out = cardCandidates(snapshot(calm), [], true, { medicines: [medicine("أ", 0)] })[0].input;
  assertEquals(low.dedupe_key, out.dedupe_key);
  assert(gotWorse(out.dedupe_key, out.body, low.body));
  assert(!gotWorse(out.dedupe_key, out.body, out.body));
  // The card saved for a Gulf customer is worded differently, and is still the same news.
  assert(!gotWorse(out.dedupe_key, out.body, inDialect(out.body, "SA")));
  assert(gotWorse(out.dedupe_key, out.body, inDialect(low.body, "SA")));
});

Deno.test("a dismissed card does not take a slot", () => {
  const all = cardCandidates(snapshot(), notes(), false, facts);
  const next = cardCandidates(snapshot({ dismissed_keys: [all[0].input.dedupe_key] }), notes(), false, facts);
  assertEquals(keys(next), keys(all).slice(1));
});

Deno.test("every card of every rule passes the real validators", async () => {
  const everything = staffNotes({
    ...input,
    pantry: [{ item_name: "رز", quantity: 9, low_stock_threshold: 1 }],
    shopping: [...input.shopping, { item_name: "رز", is_purchased: false, created_at: "2020-01-01T00:00:00Z" }],
    pharmacy: [{
      name: "مضاد حيوي بالاسم الطويل جداً جداً للتجربة",
      remaining_quantity: 0,
      is_recurring: false,
      dose_times: null,
      daily_dose_count: 1,
      units_per_dose: 1,
      expiry_date: today,
    }, {
      name: "فيتامين",
      remaining_quantity: 30,
      is_recurring: true,
      dose_times: "",
      daily_dose_count: 1,
      units_per_dose: 1,
      expiry_date: null,
    }],
    transactionDates: ["2020-01-03", "2020-01-02", "2020-01-01"],
    pendingShareRequests: [{ requested_at: "2020-01-01" }],
    familyMembers: 1,
    myOpenChores: [{ title: "ترتيب", due_date: "2020-01-01" }],
    goals: [{ title: "ادخار", target_value: 1000, current_value: 0, deadline_date: "2020-01-01", created_at: "2019-01-01" }],
    kidsWeek: {
      week: "w",
      kids: [{ alias: "الأول", assigned: 4, completed: 4, reward_total: 0 }, {
        alias: "التاني",
        assigned: 4,
        completed: 0,
        reward_total: 0,
      }],
    },
    subscriptions: ["أ", "ب"].map((title) => ({
      title,
      amount: 100,
      category: "ترفيه",
      type: null,
      billing_cycle: "monthly",
    })),
  }, new Date(NOW));
  const limited = staffNotes({
    ...input,
    monthlyLimit: 500,
    subscriptions: [{ title: "أ", amount: 100, category: null, type: null, billing_cycle: "monthly" }],
  }, new Date(NOW));
  const carded = [...everything, ...limited].filter((n) => n.card);
  const all = [
    ...cardCandidates(snapshot(), carded, false, facts),
    ...cardCandidates(snapshot({ rescue: null, obligation_detection: null }), [], false),
    ...cardCandidates(
      snapshot({ obligation_detection: null, cycle_detection: { needs_ask: true, suggested_day: 25, dedupe_key: "cycle_start_confirm_25" } }),
      [],
      false,
    ),
  ];
  assert(all.length > 20, String(all.length));
  for (const c of all) {
    const v = await validateTool(c.tool, c.input, snapshot({
      ...(c.input.dedupe_key.startsWith("cycle_") ? { cycle_detection: { needs_ask: true, dedupe_key: c.input.dedupe_key } } : {}),
    }), { ...freshContext("u"), fromRules: true });
    // What a model would write badly and the rules must not: a raw date, a currency code, «0 صنف», «1 يوم».
    assert(!/\d{4}-\d{2}-\d{2}|EGP|(^|\s)[012] (يوم|صنف|بس|دقيقة)/.test(c.input.body), c.input.body);
    assert(v.ok, `${c.input.dedupe_key}: ${(v as { reason?: string }).reason}`);
    assert(c.input.title.length <= 40);
  }
});

Deno.test("a card whose reason is gone is closed, but not after a failed read or for a weekly note", () => {
  const all = cardCandidates(snapshot(), notes(), false, facts);
  const past = all.map((c) => ({ dedupe_key: c.input.dedupe_key, body: "", updated_at: today, status: "pending", expires_at: "2099-01-01" }));
  const read = { money: true, medicines: true, bills: true };
  assertEquals(solvedKeys(past, all, read, NOW), []);
  assertEquals(solvedKeys(past, [], read, NOW), keys(all).slice(0, 3));
  assertEquals(solvedKeys(past, [], { money: false, medicines: false, bills: false }, NOW), []);
  assertEquals(solvedKeys(past.map((p) => ({ ...p, status: "acted" })), [], read, NOW), []);
});

function fakeSb(tables: Record<string, unknown[]>, failInsights = false, closed: unknown[] = []) {
  return {
    from(table: string) {
      const result = { data: tables[table] ?? [], error: failInsights && table === "zad_insights" ? { message: "down" } : null };
      // deno-lint-ignore no-explicit-any
      const q: any = { then: (ok: (v: unknown) => unknown) => Promise.resolve(result).then(ok) };
      for (const m of ["select", "eq", "is", "gte", "lte", "limit"]) q[m] = () => q;
      q.update = () => ({ eq: () => ({ in: (_: string, k: string[]) => (closed.push(...k), Promise.resolve({ error: null })) }) });
      return q;
    },
    // deno-lint-ignore no-explicit-any
  } as any;
}

Deno.test("a one-off bill is left to the bot for a customer on Telegram", async () => {
  const calm = snapshot({ available: 100, rescue: null, obligation_detection: null, cash_reconciliation: null });
  const dated = [{ title: "قسط", amount: 100, due_date: today }];
  const app = await runDailyCards(fakeSb({ zad_obligations: dated }), "u", calm, [], false, NOW);
  assertMatch(app[0].input.body, /«قسط» ميعاده يوم/);
  const bot = fakeSb({ zad_obligations: dated, telegram_bindings: [{ chat_id: 1 }] });
  assertEquals(await runDailyCards(bot, "u", calm, [], false, NOW), []);
  assertEquals(await runDailyCards(fakeSb({ zad_obligations: dated }, true), "u", calm, [], false, NOW), []);
});

Deno.test("a medicine bought since the last card closes that card", async () => {
  const calm = snapshot({ available: 100, rescue: null, obligation_detection: null, cash_reconciliation: null });
  const key = cardCandidates(calm, [], false, facts)[0].input.dedupe_key;
  const said = [{ dedupe_key: key, body: "", updated_at: `${today}T05:00:00Z`, status: "pending", expires_at: "2099-01-01" }];
  const closed: string[] = [];
  const bought = fakeSb({ zad_insights: said, zad_pharmacy_items: [medicine("دوا الضغط", 30)] }, false, closed);
  assertEquals(await runDailyCards(bought, "u", calm, [], false, NOW), []);
  assertEquals(closed, [key]);
});

Deno.test("the daily path returns before any model call", async () => {
  const src = await Deno.readTextFile(new URL("./index.ts", import.meta.url));
  const daily = src.indexOf("await runDailyCards(");
  const loop = src.indexOf("reply = await callModel({ model: MODEL_ROUTINE, system: systemPrompt, tools: TOOLS", daily);
  assert(daily > 0 && loop > daily);
  const branch = src.slice(src.lastIndexOf('if (trigger === "daily") {', daily), loop);
  assert(!branch.includes("callModel("));
  assertMatch(branch, /input_tokens: 0[\s\S]*return new Response/);
});

Deno.test("non-Telegram users get sub_due cards for subscriptions renewing within 3 days; Telegram and minors do not", async () => {
  const calm = snapshot({ available: 100, rescue: null, obligation_detection: null, cash_reconciliation: null });
  const inTwoDays = new Date(NOW + 2 * 86_400_000).toISOString().slice(0, 10);
  const inTenDays = new Date(NOW + 10 * 86_400_000).toISOString().slice(0, 10);
  const dueDay = Number(inTwoDays.slice(8, 10));
  const subs = [
    { title: "نتفلكس", amount: 150, renewal_date: null, due_day: dueDay, billing_cycle: "MONTHLY" },
    { title: "دومين", amount: 400, renewal_date: today, due_day: null, billing_cycle: "ONE_TIME" },
    { title: "بعيد", amount: 90, renewal_date: inTenDays, due_day: null, billing_cycle: "ONE_TIME" },
  ];

  const app = await runDailyCards(fakeSb({ zad_subscriptions: subs }), "u", calm, [], false, NOW);
  assertEquals(app.length, 2);
  assert(app.every((c) => c.input.dedupe_key.startsWith("sub_due_")));
  assertMatch(app[0].input.title, /تجديد اشتراك قرب/);
  assertMatch(app[0].input.body, /«نتفلكس» تجديده يوم .*: 150 جنيه/);
  assertMatch(app[1].input.body, /«دومين» تجديده يوم .*: 400 جنيه/);

  // Telegram-bound users already get runDailySubscriptionAlerts from the bot.
  const bot = fakeSb({ zad_subscriptions: subs, telegram_bindings: [{ chat_id: 1 }] });
  assertEquals(await runDailyCards(bot, "u", calm, [], false, NOW), []);

  // Minors never get subscription renewal cards.
  assertEquals(await runDailyCards(fakeSb({ zad_subscriptions: subs }), "u", calm, [], true, NOW), []);

  // Cancelled subscription closes its open sub_due card.
  const key = app[0].input.dedupe_key;
  const past = [{ dedupe_key: key, body: "", updated_at: `${today}T05:00:00Z`, status: "pending", expires_at: "2099-01-01" }];
  const closed: string[] = [];
  assertEquals(await runDailyCards(fakeSb({ zad_insights: past, zad_subscriptions: [] }, false, closed), "u", calm, [], false, NOW), []);
  assertEquals(closed, [key]);
});
