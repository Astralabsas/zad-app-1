// The family exam: twelve days where people, time, the car, money, medicine and the home meet. One made-up family, one
// fake database, the real tool. Each test checks the answer a sensible relative would give, not how it is computed.
import { assert, assertEquals, assertMatch, assertStringIncludes } from "jsr:@std/assert@1";
import type { MeshMember } from "../_shared/familyAgentMesh.ts";
import { type DayHandoffPort, execFamilyDay } from "./familyDayTool.ts";
import { intentToolHints } from "./specialists.ts";
import { freshContext } from "./validators.ts";

type Row = Record<string, unknown>;
const DAD = "11111111-1111-4111-8111-111111111111"; // the caller
const MOM = "22222222-2222-4222-8222-222222222222";
const GRAN = "33333333-3333-4333-8333-333333333333";
const KID = "44444444-4444-4444-8444-444444444444"; // nine years old
const day = "2026-12-30";
Date.now = () => Date.parse("2026-12-29T07:00:00Z"); // the day before, nine in the morning in Cairo

const MED = "دواء الضغط", DOCTOR = "دكتور الأطفال", OUTING = "خروجة العيلة";
const appt = (title: string, at: string, more: Row = {}): Row => ({
  id: `a-${title}-${at}`, title, kind: "personal", user_id: DAD, status: "upcoming", for_person: null, expected_cost: null,
  starts_at: `${day}T${at}:00+02:00`, ...more,
});
const doctor = (more: Row = {}) => appt(DOCTOR, "17:00", { kind: "medical", for_person: "يوسف", expected_cost: 300, ...more });
const outing = appt(OUTING, "19:30", { expected_cost: 400 });
/** Two doses a day and two left: enough for today, nothing for tomorrow. */
const med = (more: Row = {}): Row => ({
  id: "m1", user_id: DAD, name: MED, for_person: "تيتا", dose_times: null, remaining_quantity: 2, daily_dose_count: 2, units_per_dose: 1,
  is_private: false, ...more,
});
const milk: Row = { item_id: "s1", item_name: "لبن", days_left: 1, confidence: "known" };

interface House {
  appts?: Row[];
  /** The house driver's trips; the driver exists when this is set. */
  trips?: Array<[string, string]>;
  meds?: Row[];
  stock?: Row[];
  /** What the family paid last time. */
  bought?: Array<[string, number]>;
  ride?: number;
  available?: number | null;
  /** Tasks the refill chain opened: [medicine id, member id]. */
  refills?: Array<[string, string]>;
  /** Sleep hours each member agreed to share. */
  sleep?: Record<string, [string, string]>;
}

function family(h: House) {
  const who: Array<[string, string, string, MeshMember["memberKind"]]> = [
    [DAD, "admin", "بابا", "parent"], [MOM, "member", "ماما", "parent"], [GRAN, "member", "تيتا", "elder"], [KID, "child", "يوسف", "child"],
  ];
  const paid = h.bought ?? [];
  const tables: Record<string, Row[]> = {
    family_members: who.map(([user_id, role, alias]) => ({ user_id, role, alias, family_id: "fam", is_home: true })),
    zad_users: who.map(([id]) => ({
      id, timezone: "Africa/Cairo", country: "EG", share_rest_times: !!h.sleep?.[id],
      sleep_bed: h.sleep?.[id]?.[0] ?? null, sleep_wake: h.sleep?.[id]?.[1] ?? null,
    })),
    zad_household_members: [{ linked_user_id: KID, kind: "child", archived_at: null }],
    family_groups: [{ id: "fam", two_ok_above: null }],
    zad_household_staff: h.trips ? [{ id: "d1", family_id: "fam", kind: "driver", label: "السواق", user_id: "driver" }] : [],
    zad_trips: (h.trips ?? []).map(([title, at]) => ({
      id: `t-${title}`, title, at: `${day}T${at}:00+02:00`, staff_id: "d1", family_id: "fam", status: "pending",
    })),
    zad_appointments: h.appts ?? [],
    zad_pharmacy_items: h.meds ?? [],
    family_chores: (h.refills ?? []).map(([source_ref, assigned_to]) => ({
      family_id: "fam", source_kind: "medicine_refill", source_ref, assigned_to, is_completed: false, completed_at: null, response_status: "pending",
    })),
    zad_purchases: paid.map(([name, price], i) => ({
      user_id: DAD, transaction_id: `p${i}`, created_at: "2026-12-01T10:00:00Z", lines: [{ name, price, quantity: 1, unit: "عبوة" }],
    })),
    zad_transactions: [
      ...paid.map(([title, amount], i) => ({ id: `p${i}`, user_id: DAD, title, amount, is_expense: true, currency: "EGP", created_at: "2026-12-01T10:00:00Z" })),
      ...(h.ride ? [{ id: "r1", user_id: DAD, title: "أوبر", amount: h.ride, is_expense: true, currency: "EGP", created_at: "2026-12-10T10:00:00Z" }] : []),
    ],
  };
  const rpcs: Record<string, unknown> = {
    zad_budget_state: { available: h.available === undefined ? 800 : h.available, days_left: 6, currency: "EGP", committed: 0, committed_items: [] },
    zad_pantry_runout_for: h.stock ?? [],
  };
  const sb = {
    from: (table: string) => {
      let rows = tables[table] ?? [], single = false;
      const b: Record<string, unknown> = {};
      const keep = (f: (r: Row) => boolean) => (rows = rows.filter(f), b);
      for (const m of ["select", "order", "limit", "or"]) b[m] = () => b;
      b.eq = (c: string, v: unknown) => keep((r) => r[c] === v);
      b.neq = (c: string, v: unknown) => keep((r) => r[c] !== v);
      b.in = (c: string, v: unknown[]) => keep((r) => v.includes(r[c]));
      b.is = (c: string, v: unknown) => keep((r) => (r[c] ?? null) === v);
      b.not = (c: string, _op: string, v: unknown) => keep((r) => (r[c] ?? null) !== v);
      b.gte = (c: string, v: string) => keep((r) => String(r[c]) >= v);
      b.lte = (c: string, v: string) => keep((r) => String(r[c]) <= v);
      b.maybeSingle = () => (single = true, b);
      b.then = (ok: (v: unknown) => unknown) => Promise.resolve({ data: single ? rows[0] ?? null : rows, error: null }).then(ok);
      return b;
    },
    rpc: (fn: string) => Promise.resolve({ data: rpcs[fn] ?? null, error: null }),
    // deno-lint-ignore no-explicit-any
  } as any;

  const members: MeshMember[] = who.map(([userId, role, alias, memberKind]) => ({
    userId, memberId: `m-${userId[0]}`, alias, role, chatId: null, familyId: "fam", memberKind, birthYear: null, childMode: memberKind === "child",
  }));
  const sent: Row[] = [];
  const port: DayHandoffPort = {
    household: () => Promise.resolve({ sender: members[0], members }),
    insert: (r) => (sent.push({ ...r, status: "pending" } as unknown as Row), Promise.resolve(null)),
    dayParts: (from, d) =>
      Promise.resolve(
        sent.filter((r) => r.from_user_id === from && (r.payload as Row).day === d).toReversed()
          .map((r) => ({ to: String(r.to_user_id), status: String(r.status), message: String((r.payload as Row).message) })),
      ),
  };
  return {
    plan: () => execFamilyDay(sb, DAD, { day, action: "plan" }, undefined, port),
    yes: (shown: string) =>
      execFamilyDay(sb, DAD, { day, action: "apply", plan_key: shown.match(/plan_key=(\S+)/)?.[1] }, { ...freshContext(DAD), said: "اه" }, port),
    answer: (to: string, status: string) => sent.filter((r) => r.to_user_id === to).forEach((r) => r.status = status),
    /** What each person was sent, word for word. */
    toldTo: (id?: string) => sent.filter((r) => !id || r.to_user_id === id).map((r) => String((r.payload as Row).message)).join("\n"),
    sentTo: () => sent.map((r) => r.to_user_id),
  };
}

/** The lines that say who brings [item]: not the clash, money, reason, option, missing-fact or parts lines. */
const errands = (text: string, item = MED) =>
  text.split("\n").filter((l) => l.includes(item) && !/^(- )?(إجمالي|الفلوس|السبب|اختيار تاني|ناقصني|أجزاء الأفراد)/.test(l));
const NOT_FINE = /مفيش تعارض|كله تمام/;

Deno.test("1. doctor, medicine and an outing on 800 with six days to payday", async () => {
  const t = await family({ appts: [doctor(), outing], meds: [med()], bought: [[MED, 180]] }).plan();
  assertEquals(errands(t).length, 1, t);
  assertStringIncludes(t, "480");
  assertStringIncludes(t, "320");
  assertMatch(t, /خروجة العيلة[^\n]*(يتأجل|تتأجل)[^\n]*يوم تاني/);
  assertMatch(t, /6 أيام/);
  assertMatch(t, /السبب: \S/);
  assertMatch(t, /اختيار تاني: \S/);
  assertMatch(t, /اسأل العميل|وافق/);
  assert(!new RegExp(`${DOCTOR}[^\\n]*(يتأجل|يتنقل)`).test(t), t);
  assert(!NOT_FINE.test(t), t);
});

Deno.test("2. the driver is booked at the doctor's hour: the other trip moves, or an outside ride that fits the money", async () => {
  const h: House = { appts: [doctor()], trips: [["توصيل التمرين", "17:00"]], ride: 90 };
  const t = await family(h).plan();
  assertMatch(t, /السواق/);
  assertMatch(t, /توصيل التمرين[^\n]*يتنقل/);
  assert(!new RegExp(`${DOCTOR}[^\\n]*(يتأجل|يتنقل)`).test(t), t);
  assertMatch(t, /توصيلة[^\n]*90[^\n]*410/); // 800 - 300 - 90
  // 350 pays for the doctor, not for the ride too.
  assertMatch(await family({ ...h, available: 350 }).plan(), /توصيلة[^\n]*90[^\n]*مش هتكفي/);
});

Deno.test("3. the mother is already out that day: she brings the medicine on her way, no separate trip", async () => {
  const t = await family({ appts: [appt("زيارة قرايب", "11:00", { for_person: "ماما" })], meds: [med()], bought: [[MED, 180]] }).plan();
  assertEquals(errands(t).length, 1, t);
  assertMatch(errands(t)[0], /ماما/);
  assertMatch(errands(t)[0], /السكة|سكتها|طريقها|راجعة/);
  assertMatch(t, new RegExp(`أجزاء الأفراد: [^\\n]*ماما: [^|\\n]*${MED}`));
});

Deno.test("4. milk and the medicine end the same day: one errand for both", async () => {
  const t = await family({ meds: [med()], stock: [milk], bought: [[MED, 180], ["لبن", 40]] }).plan();
  assertEquals(errands(t).length, 1, t);
  assertStringIncludes(errands(t)[0], "لبن");
  assertEquals(errands(t, "لبن"), errands(t));
});

Deno.test("5. the needed things alone cost more than what is left: the exact gap, and what is covered first", async () => {
  const t = await family({ appts: [doctor()], meds: [med()], bought: [[MED, 180]], available: 250 }).plan();
  assertMatch(t, /ناقص[^\n]*\b230\b/); // 180 + 300 - 250
  assertMatch(t, new RegExp(`${MED}[^\\n]*الأول|الأول[^\\n]*${MED}`));
  assert(!NOT_FINE.test(t), t);
});

Deno.test("6. whoever would go is asleep or at work then: someone else, or another hour", async () => {
  const work = ["10:00", "11:00"].map((at) => appt("شغل", at, { kind: "work" }));
  const t = await family({ appts: work, meds: [med()], bought: [[MED, 180]], sleep: { [MOM]: ["02:00", "12:00"] } }).plan();
  assertEquals(errands(t).length, 1, t);
  const m = /(إنت|ماما|تيتا).*?(\d{1,2}):(\d\d) (ص|م)/.exec(errands(t)[0]);
  assert(m, t);
  const start = (Number(m[2]) % 12 + (m[4] === "م" ? 12 : 0)) * 60 + Number(m[3]);
  const busy: Record<string, [number, number]> = { "إنت": [600, 720], "ماما": [120, 720], "تيتا": [0, 0] };
  assert(start >= busy[m[1]][1] || start + 30 <= busy[m[1]][0], errands(t)[0]);
});

Deno.test("7. nobody is free at the doctor's hour: it says so and gives a later hour or an outside ride", async () => {
  const t = await family({
    appts: [
      doctor(), appt("اجتماع", "17:00", { kind: "work" }), appt("كورس", "17:00", { for_person: "ماما" }), appt("زيارة", "17:00", { for_person: "تيتا" }),
    ],
  }).plan();
  assertMatch(t, new RegExp(`محدش فاضي[^\\n]*${DOCTOR}|${DOCTOR}[^\\n]*محدش فاضي`));
  assertMatch(t, /محدش فاضي[^\n]*(توصيلة|[6-9]:\d\d م)/);
});

Deno.test("8. the mother refused her part: the new plan does not use her", async () => {
  const f = family({ appts: [appt("زيارة قرايب", "11:00", { for_person: "ماما" })], meds: [med()], bought: [[MED, 180]] });
  await f.yes(await f.plan());
  assertStringIncludes(f.toldTo(MOM), MED); // the errand travelled inside her own part
  f.answer(MOM, "declined");
  const t = await f.plan();
  assertEquals(errands(t).length, 1, t);
  assertMatch(errands(t)[0], /إنت|تيتا/);
  assert(!/ماما/.test(errands(t)[0]), t);
  assert(!/أجزاء الأفراد: [^\n]*ماما:/.test(t), t);
});

Deno.test("9. a surprise, another adult's own appointment and a private medicine: nobody reads the title", async () => {
  const f = family({
    appts: [
      appt("مفاجأة عيد ميلاد", "13:00", { for_person: "ماما" }), appt("ميعاد خاص بيها", "12:00", { user_id: MOM }),
      appt("زيارة الجيران", "16:00", { for_person: "تيتا" }),
    ],
    meds: [med(), med({ id: "m2", user_id: MOM, name: "دواء سري", for_person: null, is_private: true })],
    bought: [[MED, 180]],
  });
  const t = await f.plan();
  await f.yes(t);
  assert(!/ميعاد خاص بيها|دواء سري/.test(t + f.toldTo()), t);
  assert(!/مفاجأة/.test(f.toldTo()), f.toldTo());
  assert(!/أجزاء الأفراد: [^\n]*مفاجأة/.test(t), t);
});

Deno.test("10. the child never gets an errand, a drive or a money line, even when only the child is free", async () => {
  const f = family({
    appts: Array.from({ length: 13 }, (_, i) => appt("شغل", `${String(9 + i).padStart(2, "0")}:00`, { kind: "work" })),
    meds: [med()], stock: [milk], bought: [[MED, 180]], sleep: { [MOM]: ["01:00", "23:00"], [GRAN]: ["01:00", "23:00"] },
  });
  const t = await f.plan();
  await f.yes(t);
  assert(!/يوسف/.test([...errands(t), ...errands(t, "لبن"), ...t.split("\n").filter((l) => /الفلوس|توصيلة/.test(l))].join("\n")), t);
  assert(!f.sentTo().includes(KID));
});

Deno.test("11. a missing fact is named, and no number is made up for it", async () => {
  const noPrice = await family({ appts: [doctor({ expected_cost: null })], meds: [med()] }).plan();
  assertMatch(noPrice, new RegExp(`ناقصني[^\\n]*سعر[^\\n]*${MED}`));
  assertMatch(noPrice, new RegExp(`ناقصني[^\\n]*تكلفة[^\\n]*${DOCTOR}`));
  const noBudget = await family({ meds: [med()], bought: [[MED, 180]], available: null }).plan();
  assertMatch(noBudget, /ناقصني[^\n]*(ميزانية|المتاح)/);
  assert(!/يفضل[^\n]*\d/.test(noBudget), noBudget);
  const noCount = await family({ meds: [med({ remaining_quantity: null })] }).plan();
  assertMatch(noCount, new RegExp(`ناقصني[^\\n]*(رصيد|عدد)[^\\n]*${MED}`));
  for (const t of [noPrice, noBudget, noCount]) {
    assert(!/\d/.test(t.split("\n").filter((l) => l.startsWith("ناقصني")).join("")), t);
  }
});

Deno.test("12. a message that mixes areas reaches the plan, an ordinary one does not", () => {
  for (const q of [
    "دكتور ابني الساعة ٥ ومراتي واخدة العربية والدوا خلص ومعايا ٨٠٠ بس",
    "دوا ماما بيخلص بكرة وأنا في الشغل لحد ٦، مين يجيبه؟",
    "السواق محجوز الساعة ٥ وبنتي عندها دكتور في نفس المعاد",
    "العيال عايزين يخرجوا بكرة والقبض لسه ٦ أيام ودوا تيتا لازم ييجي",
    "ولدي عنده موعد الساعة خمس والسيارة مع زوجتي وش أسوي",
    "دوا أمي يخلص باجر وما عندي إلا ٢٠٠ لين الراتب",
    // Measured on the live rules (24 Dec): these two were read as adding a person and as a recipe.
    "ابني عنده دكتور الساعة ٥ والعربية مع مراتي ودوا ماما خلص ومعايا ٨٠٠ جنيه لحد القبض",
    "عندي دكتور لابني الخميس ٥ ومراتي واخدة العربية ومعايا ٨٠٠ جنيه، اعمل ايه؟",
  ]) {
    const hints = intentToolHints(q);
    assert(hints.includes("plan_family_day"), `${q} => ${hints}`);
    assert(!hints.includes("suggest_recipes") && !hints.includes("add_household_person"), `${q} => ${hints}`);
  }
  for (const q of [
    "فاضلي كام لحد القبض؟", "ضيف لبن للقايمة", "فكرني الساعة خمسة", "ابني عنده دكتور بكرة الساعة ٥", "دوا ماما خلص",
    "فكرني الساعة ٥ أجيب دوا ماما",
  ]) assertEquals(intentToolHints(q).includes("plan_family_day"), false, q);
  assert(intentToolHints("أعمل إيه على الغدا؟").includes("suggest_recipes"));
});

// Beside the twelve: rules the joined plan must keep.
const momOut = appt("زيارة قرايب", "11:00", { for_person: "ماما" });

Deno.test("also: a medicine whose refill task is already open is not sent a second time", async () => {
  const t = await family({ appts: [momOut], meds: [med()], refills: [["m1", "m-2"]] }).plan();
  assertMatch(t, new RegExp(`${MED}[^\\n]*مفتوحة أصلاً عند ماما`));
  assert(!new RegExp(`أجزاء الأفراد: [^\\n]*${MED}`).test(t), t);
});

Deno.test("also: a medicine its owner closed reaches the one who goes as a home errand, without its name", async () => {
  const f = family({ appts: [momOut], meds: [med({ name: "دواء مقفول", for_person: null, is_private: true })] });
  await f.yes(await f.plan());
  assertStringIncludes(f.toldTo(MOM), "حاجة للبيت");
  assert(!f.toldTo().includes("دواء مقفول"), f.toldTo());
});

Deno.test("also: a dose the balance does not reach before the errand is said", async () => {
  const t = await family({ appts: [momOut], meds: [med({ dose_times: "08:00,20:00" })] }).plan();
  assertMatch(errands(t)[0], /بدري عن كده/);
});

Deno.test("also: a finished antibiotic course is not bought again", async () => {
  assertEquals(await family({ meds: [med({ category: "مضاد حيوي", is_recurring: false })] }).plan(), "مفيش مواعيد ولا مشاوير مسجّلة في اليوم ده.");
});

Deno.test("also: an outing that ends after the shops close does not carry the errand", async () => {
  const late = appt("زيارة قرايب", "22:00", { for_person: "ماما" });
  assertMatch(errands(await family({ appts: [late], meds: [med()] }).plan())[0], /الساعة 10:00 ص/);
});

Deno.test("also: a general habit is not this home's need", async () => {
  assertEquals(await family({ stock: [{ ...milk, confidence: "prior" }] }).plan(), "مفيش مواعيد ولا مشاوير مسجّلة في اليوم ده.");
});

Deno.test("also: two doctors, one driver: an outside ride inside the money, and no doctor is postponed", async () => {
  const heart = appt("دكتور القلب", "17:00", { kind: "medical", for_person: "تيتا", expected_cost: 200 });
  const t = await family({ appts: [doctor(), heart], trips: [], ride: 90 }).plan();
  assertMatch(t, /دكتور[^\n]*بتوصيلة خارجية/);
  assertMatch(t, /ويفضل 210/); // 800 - 300 - 200 - 90
  assert(!/دكتور[^\n]*يتأجل/.test(t), t);
});
