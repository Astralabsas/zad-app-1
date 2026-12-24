import { assertEquals } from "jsr:@std/assert@1";
import { awareLine, buildCandidates, hourIn } from "./awareWiring.ts";

const now = new Date("2026-12-15T10:00:00Z");
const ctx = { nowHour: 12, sleepFrom: 23, sleepTo: 7, capLeft: 5, saidKeys: [] as string[], mutedKinds: [] };
const med = { id: "m1", name: "بنادول", remaining_quantity: 5, daily_dose_count: 2, units_per_dose: 1 };

Deno.test("low medicine becomes a health candidate; plenty does not", () => {
  const c = buildCandidates([], [], [med, { ...med, id: "m2", remaining_quantity: 100 }], now);
  assertEquals(c.map((x) => x.key), ["health:low_med:m1"]);
});
Deno.test("clash inside 48h becomes a schedule candidate, outside does not", () => {
  const a = (id: string, at: string) => ({ id, title: id, starts_at: at, kind: "other", for_person: "x" });
  const near = buildCandidates([a("1", "2026-12-16T09:00:00Z"), a("2", "2026-12-16T09:30:00Z")], [], [], now);
  assertEquals(near.length, 1);
  assertEquals(near[0].kind, "schedule");
  assertEquals(buildCandidates([a("1", "2026-12-25T09:00:00Z"), a("2", "2026-12-25T09:30:00Z")], [], [], now), []);
});
Deno.test("send/skip: sends one neutral question; skips when said, asleep or capped", () => {
  const c = buildCandidates([], [], [med], now);
  assertEquals(awareLine(c, ctx)?.text.endsWith("تحب نرتّبها؟"), true);
  assertEquals(awareLine(c, { ...ctx, saidKeys: ["health:low_med:m1"] }), null);
  assertEquals(awareLine(c, { ...ctx, capLeft: 0 }), null);
  // asleep: only urgent health (>=0.9) passes; 2 days left is 0.6 urgency
  assertEquals(awareLine(c, { ...ctx, nowHour: 2 }), null);
  assertEquals(awareLine([], ctx), null);
});
Deno.test("hourIn uses the user's timezone", () => assertEquals(hourIn("Africa/Cairo", now), 12));
Deno.test("care nudge becomes a health candidate", () => {
  const c = buildCandidates([], [], [], now, { title: "t", body: "تحب تسجّل آخر قياس؟ اسأل دكتورك." });
  assertEquals(c.length, 1);
  assertEquals(c[0].kind, "health");
});

import { doubtCandidate, moneyForesight, moneyOddities } from "./awareWiring.ts";
const tx = (daysAgo: number, amount: number, category = "طعام", is_expense = true) => ({ amount, is_expense, category, created_at: new Date(now.getTime() - daysAgo * 86_400_000).toISOString() });
Deno.test("4.23: weekly spike becomes one money question; asked key or normal week stays quiet", () => {
  const t = [tx(1, 400), tx(10, 100), tx(17, 100), tx(24, 100), tx(31, 100)];
  const o = moneyOddities(t, now);
  const c = doubtCandidate(o, []);
  assertEquals(c.length, 1);
  assertEquals(c[0].kind, "money");
  assertEquals(doubtCandidate(o, [c[0].key.slice(6)]), []);
  assertEquals(doubtCandidate(moneyOddities([tx(1, 100), tx(10, 100), tx(17, 100), tx(24, 100), tx(31, 100)], now), []), []);
});
Deno.test("4.28: falling balance gives one foresight line; flat or rising gives none", () => {
  const spend = Array.from({ length: 21 }, (_, i) => tx(i, 50));
  const c = moneyForesight(spend, 300, now);
  assertEquals(c.length, 1);
  assertEquals(c[0].key, "foresee:money:2026-12");
  assertEquals(moneyForesight([], 300, now), []);
  assertEquals(moneyForesight(Array.from({ length: 21 }, (_, i) => tx(i, 50, "راتب", false)), 300, now), []);
  assertEquals(moneyForesight(spend, NaN, now), []);
});

Deno.test("4.23: a drop in a category's spending is never asked about", () => {
  const now = new Date("2026-12-15T12:00:00Z");
  const at = (d: number) => new Date(now.getTime() - d * 86_400_000).toISOString();
  const tx = [8, 15, 22, 29].map((d) => ({ amount: 500, is_expense: true, created_at: at(d), category: "أكل" }));
  assertEquals(moneyOddities([...tx, { amount: 50, is_expense: true, created_at: at(1), category: "أكل" }], now), []);
});

import {
  buildFamilyAppointments,
  commitmentCandidates,
  filterConsentingFamilyMeds,
  gapCandidate,
  paydayCandidate,
  pickBackupMember,
  runAware,
} from "./awareWiring.ts";
Deno.test("4.29/4.18: payday gives one line; unnamed non-payday income gives one question", () => {
  const inc = (d: number, amount: number, extra = {}) => ({ ...tx(d, amount, "", false), ...extra });
  const hist = [inc(40, 8000, { category: "راتب" }), inc(70, 8000, { category: "راتب" })];
  const pay = paydayCandidate([...hist, inc(1, 8000, { category: "راتب" })], 15, null, now);
  assertEquals(pay.length, 1);
  assertEquals(pay[0].key, `payday:${inc(1, 1).created_at.slice(0, 10)}`);
  assertEquals(paydayCandidate(hist, 15, null, now), []);
  const g = gapCandidate([inc(1, 300)], null, now);
  assertEquals(g.length, 1);
  assertEquals(g[0].key.startsWith("gap:"), true);
  assertEquals(gapCandidate([inc(1, 300, { merchant_name: "ماما" })], null, now), []);
  assertEquals(gapCandidate([inc(1, 300)], inc(1, 1).created_at.slice(0, 10), now), []);
});

Deno.test("family low-med awareness: consenting non-private med uses member alias; unconsented/private/minor stays hidden", () => {
  const meds = filterConsentingFamilyMeds({
    viewerId: "u1",
    viewerMinor: false,
    familyId: "f1",
    members: [
      { user_id: "u1", role: "admin", alias: "أحمد" },
      { user_id: "u2", role: "member", alias: "موني" },
      { user_id: "u3", role: "member", alias: "سارة" },
    ],
    shares: [{ owner_id: "u2", scope: "medicines", status: "granted" }],
    childUserIds: new Set(),
    rawMeds: [
      { id: "fm1", user_id: "u2", name: "كونكور", remaining_quantity: 1, daily_dose_count: 1, units_per_dose: 1, is_private: false },
      { id: "fm2", user_id: "u2", name: "دوا خاص", remaining_quantity: 1, daily_dose_count: 1, units_per_dose: 1, is_private: true },
      { id: "fm3", user_id: "u3", name: "بنادول", remaining_quantity: 1, daily_dose_count: 1, units_per_dose: 1, is_private: false },
    ],
    aliases: new Map([["u2", "موني"], ["u3", "سارة"]]),
  });
  assertEquals(meds.map((x) => ({ id: x.id, owner_alias: x.owner_alias })), [{ id: "fm1", owner_alias: "موني" }]);
  const cands = buildCandidates([], [], meds, now);
  assertEquals(cands[0].text, "كونكور (موني) باقي منه يوم.");
  assertEquals(awareLine(cands, ctx)?.text, "كونكور (موني) باقي منه يوم. تحب نرتّبها؟");

  // Minor viewer sees zero family meds.
  assertEquals(
    filterConsentingFamilyMeds({
      viewerId: "u1",
      viewerMinor: true,
      familyId: "f1",
      members: [{ user_id: "u1", role: "child", alias: "طفل" }, { user_id: "u2", role: "member", alias: "موني" }],
      shares: [{ owner_id: "u2", scope: "medicines", status: "granted" }],
      childUserIds: new Set(["u1"]),
      rawMeds: [{ id: "fm1", user_id: "u2", name: "كونكور", remaining_quantity: 1, daily_dose_count: 1, units_per_dose: 1 }],
      aliases: new Map([["u2", "موني"]]),
    }),
    [],
  );
});

Deno.test("cross-member appointments detect schedule clashes while filtering medical/private member appointments", () => {
  const merged = buildFamilyAppointments(
    [{ id: "a1", user_id: "u1", title: "توصيل سلمى", starts_at: "2026-12-16T09:00:00Z", kind: "other", for_person: "سلمى" }],
    [
      { id: "a2", user_id: "u2", title: "امتحان سلمى", starts_at: "2026-12-16T09:30:00Z", kind: "school", for_person: "سلمى" },
      { id: "a3", user_id: "u2", title: "عيادة سرية", starts_at: "2026-12-16T09:15:00Z", kind: "medical", for_person: "موني" },
    ],
    new Map([["u2", "موني"]]),
  );
  assertEquals(merged.map((x) => x.id), ["a1", "a2"]);
  const cands = buildCandidates(merged, [], [], now);
  assertEquals(cands.length, 1);
  assertEquals(cands[0].kind, "schedule");
  assertEquals(cands[0].key.startsWith("schedule:clash:"), true);
});

Deno.test("upcoming obligations and subscriptions due within 3 days enter awarePick; far or inactive do not", () => {
  const cands = commitmentCandidates(
    [
      { id: "o1", title: "إيجار البيت", amount: 5000, due_day: 17, recurrence: "monthly", active: true },
      { id: "o2", title: "قسط بعيد", amount: 1200, due_day: 28, recurrence: "monthly", active: true },
      { id: "o3", title: "متوقف", amount: 400, due_day: 16, recurrence: "monthly", active: false },
    ],
    [
      { id: "s1", title: "نتفلكس", amount: 250, renewal_date: "2026-11-16", due_day: 16, billing_cycle: "MONTHLY", is_active: true },
      { id: "s2", title: "بعيد", amount: 100, renewal_date: "2026-12-25", due_day: 25, billing_cycle: "MONTHLY", is_active: true },
    ],
    now,
    "UTC",
  );
  assertEquals(cands.map((x) => x.key).sort(), [
    "money:due:obl:o1:2026-12-17",
    "money:due:sub:s1:2026-12-16",
  ]);
  const picked = awareLine(cands, ctx);
  // Subscription due tomorrow (2026-12-16) outranks obligation due in 2 days (2026-12-17).
  assertEquals(picked?.key, "money:due:sub:s1:2026-12-16");
});

Deno.test("runAware wires consenting family meds, cross-member clashes, and recurring commitments", async () => {
  type Row = Record<string, unknown>;
  const tables: Record<string, Row[]> = {
    zad_users: [{ id: "u1", country: "EG", timezone: "UTC", sleep_bed: "23:00", sleep_wake: "07:00" }],
    zad_attention_sends: [],
    family_members: [
      { id: "fm1", family_id: "fam1", user_id: "u1", role: "admin", alias: "أحمد", is_home: true },
      { id: "fm2", family_id: "fam1", user_id: "u2", role: "member", alias: "موني", is_home: true },
    ],
    zad_family_shares: [{ owner_id: "u2", viewer_id: "u1", family_id: "fam1", scope: "medicines", status: "granted" }],
    zad_household_members: [{ user_id: "u1", linked_user_id: "u2", display_name: "موني", kind: "adult", archived_at: null }],
    zad_pharmacy_items: [
      { id: "med_mom", user_id: "u2", name: "كونكور", remaining_quantity: 1, daily_dose_count: 1, units_per_dose: 1, is_private: false },
    ],
    zad_appointments: [],
    zad_pharmacy_doses: [],
    zad_transactions: [],
    zad_obligations: [{ id: "o1", user_id: "u1", title: "فاتورة نت", amount: 300, due_day: 17, recurrence: "monthly", active: true }],
    zad_subscriptions: [],
  };
  const pushed: Array<{ uid: string; body: string }> = [];
  const sb = {
    from: (table: string) => {
      const filters: Array<(r: Row) => boolean> = [];
      let single = false;
      const b: Record<string, unknown> = {};
      for (const m of ["select", "order", "limit", "gte", "lte", "or", "not"]) b[m] = () => b;
      b.is = (c: string, v: unknown) => (filters.push((r) => (r[c] ?? null) === v), b);
      b.eq = (c: string, v: unknown) => (filters.push((r) => r[c] === v), b);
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
        return ok({ data: single ? hit[0] ?? null : hit.slice(from, to + 1), error: null });
      };
      return b;
    },
    rpc: (name: string) => {
      if (name === "zad_active_user_ids") return { range: (a: number, z: number) => Promise.resolve({ data: ["u1"].slice(a, z + 1), error: null }) };
      if (name === "zad_is_minor_user") return Promise.resolve({ data: false, error: null });
      if (name === "zad_budget_state") return Promise.resolve({ data: {}, error: null });
      return Promise.resolve({ data: null, error: null });
    },
  };

  // deno-lint-ignore no-explicit-any
  const res = await runAware(sb as any, async (uid, _title, body) => {
    pushed.push({ uid, body });
    return "sent";
  }, now);
  assertEquals(res, { users: 1, sent: 1, skipped: 0 });
  assertEquals(pushed[0].body, "كونكور (موني) باقي منه يوم. تحب نرتّبها؟");
});

Deno.test("PRN/one-time medicines (is_recurring === false) never trigger low-stock nags", () => {
  const c = buildCandidates([], [], [
    { ...med, id: "prn1", is_recurring: false, remaining_quantity: 1 },
    { ...med, id: "rec1", is_recurring: true, remaining_quantity: 1 },
  ], now);
  assertEquals(c.map((x) => x.key), ["health:low_med:rec1"]);
});

Deno.test("pickBackupMember ranks free adult family members (care responsible first, then chore count) and surfaces proposal in clash alternatives", () => {
  const members = [
    { id: "m-dad", userId: "u-dad", alias: "بابا", role: "admin", birth_year: 1982 },
    { id: "m-mom", userId: "u-mom", alias: "ماما", role: "member", birth_year: 1985 },
    { id: "m-uncle", userId: "u-uncle", alias: "خالد", role: "member", birth_year: 1988 },
    { id: "m-kid", userId: "u-kid", alias: "سلمى", role: "child", birth_year: 2018 },
  ];
  // ماما مشغولة في نفس الوقت، خالد فاضي وعنده مهام أكتر من غيره، لكن لو ماما فاضية ومسؤولة رعاية تتقدم
  const window = { conflictedUserId: "u-dad", start: "2026-12-16T09:00:00Z", end: "2026-12-16T10:00:00Z" };
  const appts = [{ user_id: "u-mom", starts_at: "2026-12-16T09:15:00Z", status: "upcoming" }];
  const picked = pickBackupMember(window, members, appts, { "m-uncle": 7, "m-mom": 2 }, ["u-mom"], 2026);
  assertEquals(picked?.name, "خالد");
  assertEquals(picked?.prompt, "خالد فاضي وقتها ودايماً بيساعد — تحب أبلغه؟");

  // لما ماما فاضية ومسؤولة في zad_relative_care تتقدم على خالد حتى لو مهامه أكتر
  const careFirst = pickBackupMember(window, members, [], { "m-uncle": 10, "m-mom": 1 }, ["u-mom"], 2026);
  assertEquals(careFirst?.name, "ماما");
  assertEquals(careFirst?.prompt, "ماما فاضي وقتها ودايماً بيساعد — تحب أبلغه؟");

  // تعارض ميعاد طبي لتابع (سلمى) مع مشوار الأب يضيف اقتراح البديل في alternatives
  const clashCands = buildCandidates(
    [
      { id: "a1", title: "دكتور أسنان سلمى", starts_at: "2026-12-16T09:00:00Z", kind: "medical", for_person: "سلمى" },
      { id: "a2", title: "توصيل أوراق", starts_at: "2026-12-16T09:15:00Z", kind: "other", for_person: "سلمى" },
    ],
    [],
    [],
    now,
    null,
    [],
    {
      viewerId: "u-dad",
      viewerAliases: ["بابا"],
      members,
      appointments: appts,
      choreCounts: { "m-uncle": 7 },
      careResponsibleIds: [],
    },
  );
  assertEquals(clashCands[0].kind, "schedule");
  assertEquals(clashCands[0].alternatives[0], "خالد فاضي وقتها ودايماً بيساعد — تحب أبلغه؟");
});

Deno.test("wave4 wiring hooks: ZAD_DECISION_CARD, ZAD_OPTION_IMPACT, and ZAD_CITY_CONTEXT activate only when === '1'", async () => {
  const prevCard = Deno.env.get("ZAD_DECISION_CARD");
  const prevImpact = Deno.env.get("ZAD_OPTION_IMPACT");
  const prevCity = Deno.env.get("ZAD_CITY_CONTEXT");
  try {
    Deno.env.set("ZAD_DECISION_CARD", "1");
    Deno.env.set("ZAD_OPTION_IMPACT", "1");
    Deno.env.set("ZAD_CITY_CONTEXT", "1");

    // 4.1 Decision card formatting on awareLine
    const medCands = buildCandidates([], [], [med], now);
    const cardLine = awareLine(medCands, ctx);
    assertEquals(cardLine?.text.includes("عشان الكمية المتبقية مقسومة على الجرعة اليومية"), true);
    assertEquals(cardLine?.text.includes("أو ممكن: تجديد من الصيدلية"), true);
    assertEquals(cardLine?.text.endsWith("تحب نرتّبها؟"), true);

    // 4.3 Option impact enrichment on clash alternatives
    const clashCands = buildCandidates(
      [
        { id: "a1", title: "دكتور أسنان", starts_at: "2026-12-16T09:00:00Z", kind: "medical", for_person: "سلمى" },
        { id: "a2", title: "توصيل أوراق", starts_at: "2026-12-16T09:15:00Z", kind: "other", for_person: "سلمى" },
      ],
      [],
      [],
      now,
    );
    assertEquals(
      clashCands[0].alternatives.some((a) => a.includes("بلا تكلفة، تأجيل ١ ساعة (الأنسب)")),
      true,
    );

    // 4.19 City context candidate via runAware
    type Row = Record<string, unknown>;
    const tables: Record<string, Row[]> = {
      zad_users: [{ id: "u1", country: "EG", timezone: "UTC", sleep_bed: "23:00", sleep_wake: "07:00" }],
      zad_attention_sends: [],
      family_members: [],
      zad_appointments: [],
      zad_pharmacy_doses: [],
      zad_pharmacy_items: [],
      zad_transactions: [],
      zad_obligations: [],
      zad_subscriptions: [],
      zad_customer_profile: [{ user_id: "u1", city: "القاهرة" }],
      zad_user_city: [{ user_id: "u1", city: "الإسكندرية", country: "EG" }],
    };
    const pushed: Array<{ uid: string; body: string }> = [];
    const sb = {
      from: (table: string) => {
        const filters: Array<(r: Row) => boolean> = [];
        let single = false;
        const b: Record<string, unknown> = {};
        for (const m of ["select", "order", "limit", "gte", "lte", "or", "not"]) b[m] = () => b;
        b.is = (c: string, v: unknown) => (filters.push((r) => (r[c] ?? null) === v), b);
        b.eq = (c: string, v: unknown) => (filters.push((r) => r[c] === v), b);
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
          return ok({ data: single ? hit[0] ?? null : hit.slice(from, to + 1), error: null });
        };
        return b;
      },
      rpc: (name: string) => {
        if (name === "zad_active_user_ids") return { range: (a: number, z: number) => Promise.resolve({ data: ["u1"].slice(a, z + 1), error: null }) };
        if (name === "zad_is_minor_user") return Promise.resolve({ data: false, error: null });
        if (name === "zad_budget_state") return Promise.resolve({ data: {}, error: null });
        return Promise.resolve({ data: null, error: null });
      },
    };
    // deno-lint-ignore no-explicit-any
    const res = await runAware(sb as any, async (uid, _title, body) => {
      pushed.push({ uid, body });
      return "sent";
    }, now);
    assertEquals(res, { users: 1, sent: 1, skipped: 0 });
    assertEquals(pushed[0].body.includes("أهلاً بيك في الإسكندرية"), true);
    assertEquals(String(tables.zad_attention_sends[0].channel).startsWith("aware:city:domestic_trip:2026-12-15"), true);
  } finally {
    if (prevCard === undefined) Deno.env.delete("ZAD_DECISION_CARD");
    else Deno.env.set("ZAD_DECISION_CARD", prevCard);
    if (prevImpact === undefined) Deno.env.delete("ZAD_OPTION_IMPACT");
    else Deno.env.set("ZAD_OPTION_IMPACT", prevImpact);
    if (prevCity === undefined) Deno.env.delete("ZAD_CITY_CONTEXT");
    else Deno.env.set("ZAD_CITY_CONTEXT", prevCity);
  }
});

Deno.test("4.18 wiring hook: ZAD_UNEXPLAINED_REPLAN stays OFF by default and emits one replan question when === '1'", async () => {
  const prevReplan = Deno.env.get("ZAD_UNEXPLAINED_REPLAN");
  type Row = Record<string, unknown>;
  const makeSb = (tables: Record<string, Row[]>, budgetState: Record<string, unknown>) => ({
    from: (table: string) => {
      const filters: Array<(r: Row) => boolean> = [];
      let single = false;
      const b: Record<string, unknown> = {};
      for (const m of ["select", "order", "limit", "gte", "lte", "or", "not"]) b[m] = () => b;
      b.is = (c: string, v: unknown) => (filters.push((r) => (r[c] ?? null) === v), b);
      b.eq = (c: string, v: unknown) => (filters.push((r) => r[c] === v), b);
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
        return ok({ data: single ? hit[0] ?? null : hit.slice(from, to + 1), error: null });
      };
      return b;
    },
    rpc: (name: string) => {
      if (name === "zad_active_user_ids") return { range: (a: number, z: number) => Promise.resolve({ data: ["u1"].slice(a, z + 1), error: null }) };
      if (name === "zad_is_minor_user") return Promise.resolve({ data: false, error: null });
      if (name === "zad_budget_state") return Promise.resolve({ data: budgetState, error: null });
      return Promise.resolve({ data: null, error: null });
    },
  });

  const baseTables = (): Record<string, Row[]> => ({
    zad_users: [{ id: "u1", country: "EG", timezone: "UTC", sleep_bed: "23:00", sleep_wake: "07:00" }],
    zad_attention_sends: [],
    family_members: [],
    zad_appointments: [],
    zad_pharmacy_doses: [],
    zad_pharmacy_items: [],
    zad_transactions: [],
    zad_obligations: [],
    zad_subscriptions: [],
    zad_memory: [],
  });
  const budgetState = {
    balance_before: 5000,
    actual_balance: 4400,
    balance_anchored_at: "2026-12-14T00:00:00Z",
    remaining: 4400,
  };

  try {
    // Flag OFF by default: no replan candidate sent
    Deno.env.delete("ZAD_UNEXPLAINED_REPLAN");
    const offTables = baseTables();
    const offPushed: string[] = [];
    // deno-lint-ignore no-explicit-any
    const offRes = await runAware(makeSb(offTables, budgetState) as any, async (_u, _t, body) => {
      offPushed.push(body);
      return "sent";
    }, now);
    assertEquals(offRes, { users: 1, sent: 0, skipped: 1 });
    assertEquals(offPushed.length, 0);

    // Flag ON ("1"): emits ONE concise Arabic replan question with aware:replan:* channel
    Deno.env.set("ZAD_UNEXPLAINED_REPLAN", "1");
    const onTables = baseTables();
    const onPushed: string[] = [];
    // deno-lint-ignore no-explicit-any
    const onRes = await runAware(makeSb(onTables, budgetState) as any, async (_u, _t, body) => {
      onPushed.push(body);
      return "sent";
    }, now);
    assertEquals(onRes, { users: 1, sent: 1, skipped: 0 });
    assertEquals(onPushed[0].includes("٦٠٠ ناقصة من الرصيد"), true);
    assertEquals(onTables.zad_attention_sends[0].channel, "aware:replan:balance_drift:less");

    // 4.23 memory resolution suppresses re-asking even when flag is ON
    const memTables = baseTables();
    memTables.zad_memory = [{ user_id: "u1", scope: "unsure_resolved", note: "[topic:balance_drift:less] صيانة عربية", superseded_by: null }];
    const memPushed: string[] = [];
    // deno-lint-ignore no-explicit-any
    const memRes = await runAware(makeSb(memTables, budgetState) as any, async (_u, _t, body) => {
      memPushed.push(body);
      return "sent";
    }, now);
    assertEquals(memRes, { users: 1, sent: 0, skipped: 1 });
    assertEquals(memPushed.length, 0);
  } finally {
    if (prevReplan === undefined) Deno.env.delete("ZAD_UNEXPLAINED_REPLAN");
    else Deno.env.set("ZAD_UNEXPLAINED_REPLAN", prevReplan);
  }
});
