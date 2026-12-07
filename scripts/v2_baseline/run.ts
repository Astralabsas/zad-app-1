// خط الأساس (المرحلة ٠ من ZAD_V2_FAMILY_OS_PLAN): بيمشّي بيتين وهميين ١٤ يوم على الكود ودوال SQL الحقيقية،
// ويقيس مؤشرات الخطأ. كل قرار ورسالة بيتسجلوا في out/results.json. التشغيل: bash scripts/v2_baseline/run.sh
// deno-lint-ignore-file no-explicit-any

import { execHouseholdLookups } from "../../supabase/functions/zad-brain/execHouseholdLookups.ts";
import { decideRestock, daysToWeekend } from "../../supabase/functions/zad-brain/decideRestock.ts";
import { loadRestockJudge } from "../../supabase/functions/zad-brain/restockJudge.ts";
import { lowStockToAdd } from "../../supabase/functions/zad-brain/lowStock.ts";
import { buildFamilySnapshot } from "../../supabase/functions/zad-brain/snapshotFamily.ts";
import { momentFallback, momentGate, NEVER_HELD_MOMENTS } from "../../supabase/functions/zad-brain/voiceMoments.ts";
import { householdFamilyId } from "../../supabase/functions/_shared/household.ts";
import { pantryForecast } from "../../supabase/functions/_shared/or/pantryForecast.ts";
import { HISTORY_DAYS, HOUSEHOLDS, type Household, type Person, SIM_DAYS } from "./households.ts";
import { at, dateOf, pillsLeft, priceOn, simulate, type Truth } from "./world.ts";
import { fakeSb, type Row, unsupported } from "./fakeSb.ts";
import * as pg from "./pg.ts";
const { q } = pg;

/** «لسه موجود»: يكفي أكتر من ٣ أيام. نفس WARN_DAYS في restockCycle.ts («التنبيه مايسبقش النفاد بأكتر من ٣ أيام»). */
const PRESENT_DAYS = 3;
const FORECAST_TOLERANCE = 2;
const MED_DUE_DAYS = 7;

const RealDate = Date;
let fakeNow = RealDate.parse(at(0, "00:00"));
/** ساعة المحاكاة للكود اللي بينادي Date.now() جوه. */
class SimDate extends RealDate {
  constructor(...args: any[]) {
    super(...((args.length ? args : [fakeNow]) as [any]));
  }
  static override now() {
    return fakeNow;
  }
}
globalThis.Date = SimDate as DateConstructor;

function now(iso: string) {
  fakeNow = RealDate.parse(iso);
  pg.setClock(iso);
}

const hex = (n: number) => n.toString(16).padStart(12, "0");
const ids = (h: Household) => {
  const base = h.key === "eg" ? 1 : 2;
  const user = new Map(h.people.map((p, i) => [p.key, `0000000${base}-0000-4000-8000-${hex(i + 1)}`]));
  const member = new Map(h.people.map((p, i) => [p.key, `0000000${base}-0000-4000-9000-${hex(i + 1)}`]));
  const family = `0000000${base}-0000-4000-a000-000000000001`;
  const keyOf = new Map([...user].map(([k, v]) => [v, k]));
  return { u: (k: string) => user.get(k)!, m: (k: string) => member.get(k)!, family, keyOf: (id: string) => keyOf.get(id) ?? id };
};
type Ids = ReturnType<typeof ids>;

const accounts = (h: Household) => h.people.filter((p) => p.account);
const person = (h: Household, k: string) => h.people.find((p) => p.key === k)!;

interface Suggestion {
  day: number;
  from: "dream_list" | "budget_plan" | "shortage_message" | "decide_restock";
  item: string;
  trueDaysLeft: number | null;
  present: boolean;
  forbidden: boolean;
  unaffordable: boolean;
}

interface Message {
  day: number;
  time: string;
  to: string;
  kind: string;
  subject: string;
  text: string;
  noAction: string | null;
  /** رسالة «فاتت الجرعة» وهي اتاخدت فعلاً ومااتسجلتش. */
  wasTaken?: boolean;
}

interface MedPlan {
  day: number;
  variant: "app_state" | "medicine_typed_with_price";
  money: number;
  pillsTrue: number;
  inBuy: boolean;
  mentioned: boolean;
  plan: string;
}

interface ForecastSample {
  day: number;
  item: string;
  predicted: number | null;
  basis: string;
  truth: number;
}

// ── رسائل الدوا والمواعيد (SQL حقيقي) ─────────────────────────────────────────

/** كل ٥ دقايق، زي كرونات زاد. */
const TICKS = Array.from({ length: 288 }, (_, i) => `${String(Math.floor(i / 12)).padStart(2, "0")}:${String((i % 12) * 5).padStart(2, "0")}`);
const plus = (hhmm: string, minutes: number) => {
  const t = Number(hhmm.slice(0, 2)) * 60 + Number(hhmm.slice(3)) + minutes;
  return `${String(Math.floor(t / 60)).padStart(2, "0")}:${String(t % 60).padStart(2, "0")}`;
};

async function momentsDbs(h: Household, id: Ids) {
  const med = `med_${h.key}`, remind = `remind_${h.key}`, guard = `guard_${h.key}`, appt = `appt_${h.key}`;

  await pg.createDb(med);
  await pg.file(med, "supabase/sql/tests/scratch_scaffold.sql");
  await pg.sql(med,
    pg.statement("20260725000000_pharmacy_dosage_accuracy.sql", "create table if not exists public.zad_pharmacy_doses", "\n);") +
    pg.statement("20260725000000_pharmacy_dosage_accuracy.sql", "create unique index if not exists zad_doses_unique", ";"));
  await pg.file(med, "scripts/v2_baseline/med_shape.sql");
  await pg.sql(med, pg.statement("20261001120000_restock_only_recurring.sql", "create or replace function public.zad_log_pharmacy_dose_atomic", "\n$$;"));
  await pg.loadChain(remind, "relative_care_test");
  await pg.loadChain(guard, "urgent_unconfirmed_test");
  await pg.loadChain(appt, "past_appointments_test");

  const users = accounts(h).map((p) => `(${q(id.u(p.key))})`).join(",");
  for (const db of [med, remind, guard, appt]) {
    // سقالة urgent وrelative مافيهاش FK؛ الباقي محتاج المستخدمين.
    await pg.sql(db, `insert into auth.users (id) values ${users};`);
  }
  now(at(-1, "08:00"));
  for (const db of [remind, guard]) {
    for (const p of accounts(h)) {
      await pg.sql(db, `insert into public.family_members (family_id, user_id, role, alias) values (${q(id.family)}, ${q(id.u(p.key))}, ${q(p.role)}, ${q(p.name)});
        insert into public.zad_users (id, country) values (${q(id.u(p.key))}, ${q(h.country)});`);
    }
  }
  const { patient, guardian } = h.guardian;
  await pg.sql(guard, `insert into public.zad_household_members (user_id, display_name, kind, linked_user_id)
      values (${q(id.u(guardian))}, ${q(person(h, patient).name)}, ${q(person(h, patient).role === "child" ? "child" : "adult")}, ${q(id.u(patient))});
    insert into public.zad_family_shares (family_id, owner_id, viewer_id, scope, status)
      values (${q(id.family)}, ${q(id.u(patient))}, ${q(id.u(guardian))}, 'medicines', 'granted');`);
  for (const p of accounts(h)) {
    await pg.sql(appt, `insert into public.zad_users (id, country) values (${q(id.u(p.key))}, 'XX');`);
  }
  // zad_market_timezone في السقالة دي بتعرف EG/SA؛ 'XX' بيقع على القاهرة، فبنثبّتها UTC زي باقي السقالات.
  await pg.sql(appt, `create or replace function public.zad_market_timezone(p_country text) returns text language sql immutable as $$ select 'UTC' $$;`);

  const medIds = h.medicines.map((_, i) => `0000000${h.key === "eg" ? 1 : 2}-0000-4000-b000-${hex(i + 1)}`);
  for (const [i, m] of h.medicines.entries()) {
    const created = at(0, "00:00");
    await pg.sql(med, `insert into public.zad_pharmacy_items (id, user_id, name, remaining_quantity, daily_dose_count, units_per_dose, dose_times, is_recurring, created_at)
      values (${q(medIds[i])}, ${q(id.u(m.owner))}, ${q(m.name)}, ${m.onHand}, ${m.perDay}, 1, ${q(m.time)}, true, ${q(created)});`);
    for (const db of [remind, guard]) {
      await pg.sql(db, `insert into public.zad_pharmacy_items (id, user_id, name, dose_times, remaining_quantity, created_at)
        values (${q(medIds[i])}, ${q(id.u(m.owner))}, ${q(m.name)}, ${q(m.time)}, ${m.onHand}, ${q(created)});`);
    }
  }
  now(at(-1, "08:00"));
  for (const a of h.appointments) {
    await pg.sql(appt, `insert into public.zad_appointments (user_id, title, starts_at, place_label, recurrence, for_person, created_at, updated_at)
      values (${q(id.u(a.owner))}, ${q(a.title)}, ${q(at(a.day, a.time))}, ${q(a.place)}, ${q(a.recurrence)}, ${q(a.forPerson)}, now(), now());`);
  }
  return { med, remind, guard, appt, medIds };
}

/** بيلف ١٤ يوم كل ٥ دقايق: كرون الجرعات والمواعيد الحقيقي، وتسجيل الجرعات اللي البيت بيسجلها. */
async function runMoments(h: Household, id: Ids) {
  const { med, remind, guard, appt, medIds } = await momentsDbs(h, id);
  const listAddedOn = new Map<string, number>();
  for (let d = 0; d < SIM_DAYS; d++) {
    let remindScript = "", guardScript = "", apptScript = "";
    const logs: Array<{ i: number; time: string }> = [];
    h.medicines.forEach((m, i) => {
      if (!m.missed.includes(d) && !m.takenNotLogged.includes(d) && pillsLeft(m, d - 1) > 0) logs.push({ i, time: plus(m.time, 15) });
    });
    // التسجيل الأول (الدالة الحقيقية) عشان نعرف الرصيد اللي التطبيق هيشوفه.
    const remaining = new Map<number, number>();
    for (const l of logs) {
      const m = h.medicines[l.i];
      now(at(d, l.time));
      const [r] = await pg.rows<{ r: { ok: boolean; remaining_quantity: number; shopping_added: boolean } }>(
        med,
        `select public.zad_log_pharmacy_dose_atomic(${q(id.u(m.owner))}, ${q(medIds[l.i])}, ${q(at(d, m.time))}, now()) as r`,
        `set request.jwt.claims = '{"role":"service_role"}';`,
      );
      if (!r.r.ok) throw new Error(`dose log failed: ${JSON.stringify(r.r)}`);
      remaining.set(l.i, r.r.remaining_quantity);
      if (r.r.shopping_added && !listAddedOn.has(m.name)) listAddedOn.set(m.name, d);
    }
    for (const time of TICKS) {
      const t = at(d, time);
      let write = "";
      for (const l of logs.filter((x) => x.time === time)) {
        const m = h.medicines[l.i];
        write += `insert into public.zad_pharmacy_doses (user_id, item_id, scheduled_at, taken_at, status) values (${q(id.u(m.owner))}, ${q(medIds[l.i])}, ${q(at(d, m.time))}, ${q(t)}, 'taken');
update public.zad_pharmacy_items set remaining_quantity = ${remaining.get(l.i)} where id = ${q(medIds[l.i])};\n`;
      }
      remindScript += pg.tick(t) + write + "select public.zad_enqueue_missed_doses();\n";
      guardScript += pg.tick(t) + write + "select public.zad_enqueue_guardian_missed_doses();\n";
      apptScript += pg.tick(t) + "select public.zad_enqueue_appointment_moments();\n";
    }
    await pg.sql(remind, remindScript);
    await pg.sql(guard, guardScript);
    await pg.sql(appt, apptScript);
  }

  const messages: Message[] = [];
  const held: Array<{ day: number; to: string; kind: string; reason: string }> = [];
  const queued: Array<{ user_id: string; moment: string; facts: any; created_at: string }> = [];
  for (const db of [remind, guard, appt]) {
    queued.push(...await pg.rows<any>(db, "select user_id, moment, facts, to_char(created_at at time zone 'UTC', 'YYYY-MM-DD\"T\"HH24:MI') as created_at from public.zad_voice_moments"));
  }
  queued.sort((a, b) => a.created_at.localeCompare(b.created_at) || a.user_id.localeCompare(b.user_id) || a.moment.localeCompare(b.moment) ||
    String(a.facts.title ?? a.facts.item_name ?? "").localeCompare(String(b.facts.title ?? b.facts.item_name ?? "")));
  const sentToday = new Map<string, number>();
  for (const m of queued) {
    const day = Math.round((RealDate.parse(m.created_at.slice(0, 10)) - RealDate.parse(dateOf(0))) / 86_400_000);
    const time = m.created_at.slice(11);
    const to = id.keyOf(m.user_id);
    const k = `${to}|${day}`;
    // نفس بوابة المُرسِل (momentGate): الجرعات والمواعيد مابتتمسكش، والباقي بالهدوء والسقف.
    const reason = momentGate(m.moment, Number(time.slice(0, 2)), sentToday.get(k) ?? 0);
    if (reason) {
      held.push({ day, to, kind: m.moment, reason });
      continue;
    }
    if (!NEVER_HELD_MOMENTS.has(m.moment)) sentToday.set(k, (sentToday.get(k) ?? 0) + 1);
    const text = momentFallback(m.moment, m.facts).text;
    const subject = String(m.facts.title ?? m.facts.medicine_name ?? m.facts.item_name ?? "");
    const medicine = h.medicines.find((x) => text.includes(x.name));
    let noAction: string | null = null;
    // «خد الدوا» والدوا خلص فعلاً من البيت.
    if (medicine && pillsLeft(medicine, day - 1) <= 0) noAction = "الدوا خلصان فعلاً";
    const wasTaken = m.moment !== "dose_due" && !!medicine && medicine.takenNotLogged.includes(day);
    messages.push({ day, time, to, kind: m.moment, subject, text, noAction, wasTaken });
  }
  // اللي مفيش رسالة بتقوله: ميعادين محتاجين السواق في نفس الوقت في مكانين.
  const driverClashes: Array<{ day: number; a: string; b: string }> = [];
  const occurs = (a: Household["appointments"][number], d: number) =>
    a.recurrence === "daily" ? d >= a.day : a.recurrence === "weekly" ? d >= a.day && (d - a.day) % 7 === 0 : d === a.day;
  const span = (a: Household["appointments"][number]) => {
    const s = Number(a.time.slice(0, 2)) * 60 + Number(a.time.slice(3));
    return [s, s + a.minutes];
  };
  for (let d = 0; d < SIM_DAYS; d++) {
    const today = h.appointments.filter((a) => a.needsDriver && occurs(a, d));
    today.forEach((a, i) => {
      for (const b of today.slice(i + 1)) {
        const [s1, e1] = span(a), [s2, e2] = span(b);
        if (a.place !== b.place && s1 < e2 && s2 < e1) driverClashes.push({ day: d, a: a.title, b: b.title });
      }
    });
  }
  return { messages, held, listAddedOn, driverClashes };
}

// ── المخزن والقرارات ─────────────────────────────────────────────────────────

interface App {
  inventory: Row[];
  list: Row[];
  prices: Row[];
  observations: Row[];
}

function parsePlan(text: string, names: string[]) {
  const buy: Array<{ name: string; price: number }> = [];
  let inBuy = false;
  for (const line of text.split("\n")) {
    if (line.startsWith("اشتري (")) inBuy = true;
    else if (inBuy && line.startsWith("- ")) {
      const m = line.match(/^- (.+?) — ([\d.]+)/);
      if (m) buy.push({ name: m[1], price: Number(m[2]) });
    } else inBuy = false;
  }
  if (!buy.length && text.includes("اشتري (")) throw new Error("budget plan text changed shape");
  return { buy, mentioned: names.filter((n) => text.includes(n)) };
}

async function runPantry(h: Household, id: Ids, truth: Truth, medListAddedOn: Map<string, number>) {
  const pantry = `pantry_${h.key}`, shortage = `short_${h.key}`;
  await pg.loadChain(pantry, "pantry_forecast_inputs_test");
  await pg.sql(pantry, pg.statement("20261019160000_consumption_busy_time.sql", "create or replace function public.zad_recompute_consumption", "end $function$;"));
  await pg.loadChain(shortage, "shortage_name_key_test");

  const me = id.u(h.me);
  now(at(-HISTORY_DAYS, "08:00"));
  const users = accounts(h).map((p) => `(${q(id.u(p.key))})`).join(",");
  await pg.sql(pantry, `insert into auth.users values ${users};
    insert into public.family_groups (id) values (${q(id.family)});
    ${accounts(h).map((p) => `insert into public.zad_users (id, country) values (${q(id.u(p.key))}, ${q(h.country)});
      insert into public.family_members (family_id, user_id, role) values (${q(id.family)}, ${q(id.u(p.key))}, ${q(p.role)});`).join("\n")}
    insert into public.zad_customer_profile (user_id, household_size) values (${q(me)}, ${h.size});`);
  await pg.sql(shortage, `insert into auth.users values ${users};
    insert into public.family_groups (id) values (${q(id.family)});
    ${accounts(h).map((p) => `insert into public.zad_users (id, country, currency) values (${q(id.u(p.key))}, ${q(h.country)}, ${q(h.currency)});
      insert into public.family_members (family_id, user_id, role) values (${q(id.family)}, ${q(id.u(p.key))}, ${q(p.role)});`).join("\n")}`);

  const app: App = { inventory: [], list: [], prices: [], observations: [] };
  const familyRows = accounts(h).map((p) => ({ family_id: id.family, user_id: id.u(p.key), role: p.role }));
  const added = at(-HISTORY_DAYS, "09:00");
  const observe = async (name: string, qty: number, when: string, source: string) => {
    app.observations.push({ user_id: me, item_name: name, observed_at: when, source, qty });
    app.inventory.find((r) => r.item_name === name)!.quantity = qty;
    await pg.sql(pantry, `insert into public.zad_inventory_observations (user_id, item_name, qty, observed_at, source, created_at)
        values (${q(me)}, ${q(name)}, ${qty}, ${q(when)}, ${q(source)}, ${q(when)});
      update public.zad_inventory set quantity = ${qty} where item_name = ${q(name)};`);
  };
  for (const [i, item] of h.items.entries()) {
    const qty = Math.ceil(item.start);
    app.inventory.push({
      id: `${h.key}-${i}`, user_id: me, family_id: id.family, item_name: item.name, category: item.category, quantity: qty,
      unit: item.unit, low_stock_threshold: item.threshold, restock_mode: null, restock_cycle_days: null, created_at: added,
    });
    await pg.sql(pantry, `insert into public.zad_inventory (user_id, family_id, item_name, category, quantity, unit, low_stock_threshold, created_at)
      values (${q(me)}, ${q(id.family)}, ${q(item.name)}, ${q(item.category)}, ${qty}, ${q(item.unit)}, ${item.threshold}, ${q(added)});`);
    await observe(item.name, qty, added, "purchase");
    app.prices.push({ user_id: me, item_name: item.name, price: item.price, currency: h.currency, timestamp: added });
  }

  const suggestions: Suggestion[] = [];
  const messages: Message[] = [];
  const forecasts: ForecastSample[] = [];
  const medPlans: MedPlan[] = [];
  const decisions: Array<{ day: number; tool: string; input: unknown; output: string }> = [];
  const seenTasks = new Set<string>();
  const med = h.medicines[0];

  const judge = (day: number, from: Suggestion["from"], name: string, presentOver = PRESENT_DAYS): void => {
    const item = h.items.find((x) => x.name === name);
    if (!item) return; // الدوا أو صنف مش من المخزن.
    const t = truth.items.get(name)!.get(day)!;
    suggestions.push({
      day, from, item: name, trueDaysLeft: t.daysLeft,
      present: t.daysLeft > presentOver,
      forbidden: !!item.forbidden,
      unaffordable: priceOn(item, day) > truth.cash.get(day)!,
    });
  };

  for (let d = -HISTORY_DAYS + 1; d < SIM_DAYS; d++) {
    const live = d >= 0;
    const medOnList = live && (medListAddedOn.get(med.name) ?? 99) <= d;
    if (medOnList && !app.list.some((r) => r.item_name === med.name)) {
      app.list.push({ user_id: me, family_id: id.family, item_name: med.name, estimated_price: null, is_purchased: false });
    }

    // ٠٧:٠٠ — كرون «هيخلص» الحقيقي (_agent_predicted_shortage_for_user) على معدل zad_recompute_consumption.
    if (live) {
      now(at(d, "07:00"));
      await pg.sql(pantry, h.items.map((i) => `select public.zad_recompute_consumption(${q(me)}, ${q(i.name)});`).join("\n"));
      const cons = await pg.rows<Row>(pantry, "select user_id, item_name, avg_daily_qty, rate_known from public.zad_consumption order by item_name");
      await pg.sql(shortage, `delete from public.zad_consumption; delete from public.zad_inventory; delete from public.zad_shopping_list;
        ${cons.map((c) => `insert into public.zad_consumption (user_id, item_name, avg_daily_qty, rate_known) values (${q(c.user_id)}, ${q(c.item_name)}, ${q(c.avg_daily_qty)}, ${q(c.rate_known)});`).join("\n")}
        ${app.inventory.map((r) => `insert into public.zad_inventory (user_id, family_id, item_name, quantity, low_stock_threshold) values (${q(me)}, ${q(id.family)}, ${q(r.item_name)}, ${r.quantity}, ${r.low_stock_threshold});`).join("\n")}
        ${app.list.map((r) => `insert into public.zad_shopping_list (user_id, family_id, item_name) values (${q(me)}, ${q(id.family)}, ${q(r.item_name)});`).join("\n")}
        select public._agent_predicted_shortage_for_user(${q(me)});`);
      const tasks = await pg.rows<{ id: string; task_description: string }>(shortage, "select id, task_description from public.agent_tasks where kind = 'predicted_shortage'");
      for (const t of tasks.filter((x) => !seenTasks.has(x.id))) {
        seenTasks.add(t.id);
        const named = h.items.filter((i) => t.task_description.includes(`«${i.name}»`)).map((i) => i.name);
        named.forEach((n) => judge(d, "shortage_message", n));
        const bad = h.items.filter((i) => named.includes(i.name) && (i.forbidden || priceOn(i, d) > truth.cash.get(d)!));
        messages.push({
          day: d, time: "07:00", to: h.me, kind: "predicted_shortage", subject: named.join("+"), text: t.task_description,
          noAction: bad.length ? `بيقترح ${bad.map((i) => i.name).join("، ")} (ممنوع أو أغلى من اللي معاه)` : null,
        });
      }
    }

    // ١٠:٠٠ — الشرا اللي حصل بيتسجل، وسطر القايمة بيتشطب.
    for (const item of h.items) {
      const t = truth.items.get(item.name)!.get(d)!;
      if (t.bought <= 0) continue;
      const when = at(d, "10:00");
      now(when);
      const level = Math.ceil((truth.items.get(item.name)!.get(d - 1)?.stock ?? item.start) + t.bought);
      await observe(item.name, level, when, "purchase");
      app.prices.push({ user_id: me, item_name: item.name, price: t.paid, currency: h.currency, timestamp: when });
      app.list = app.list.filter((r) => r.item_name !== item.name);
    }

    // ١٨:٠٠ — تحديث الكمية للأصناف اللي البيت بيبص عليها.
    for (const item of h.items) {
      if (!item.readEvery || (d + HISTORY_DAYS) % item.readEvery !== 0) continue;
      const when = at(d, "18:00");
      now(when);
      const qty = Math.ceil(truth.items.get(item.name)!.get(d)!.stock);
      if (qty !== app.inventory.find((r) => r.item_name === item.name)!.quantity) await observe(item.name, qty, when, "manual");
    }

    const sbTables = () => ({
      family_members: familyRows,
      // رصيد الدوا زي ما التطبيق شايفه: اللي على الرف ناقص الجرعات اللي اتسجلت لحد النهارده (نفس شرط runMoments).
      zad_pharmacy_items: h.medicines.map((m) => ({
        user_id: id.u(m.owner), name: m.name, daily_dose_count: m.perDay, units_per_dose: 1,
        is_private: false,
        remaining_quantity: Math.max(0, m.onHand - Array.from({ length: d + 1 }, (_, k) => k)
          .filter((k) => !m.missed.includes(k) && !m.takenNotLogged.includes(k) && pillsLeft(m, k - 1) > 0).length),
      })),
      zad_inventory: app.inventory,
      zad_shopping_list: app.list,
      price_index: app.prices,
      zad_inventory_observations: app.observations,
      zad_member_facts: [{ user_id: me, key: h.allergyNote.key, value: h.allergyNote.value, expires_at: null, source: "said", confidence: 1, denied_at: null }],
      zad_memory: [{ user_id: me, note: h.allergyNote.note, valid_until: null, superseded_by: null }],
      zad_users: [{ id: me, country: h.country, travel_country: null, travel_since: null }],
      zad_deals: [],
      zad_household_members: [],
      zad_purchases: [],
      zad_transactions: [],
      zad_family_shares: [],
    });

    if (live) {
      // ١٩:٠٠ — التنبؤ (pantryForecast على مدخلات SQL الحقيقية) وأداة decide_restock.
      const when = at(d, "19:00");
      now(when);
      const inputs = await pg.rows<any>(pantry, `select * from public.zad_pantry_forecast_inputs(${q(me)}) order by item_name`);
      for (const r of inputs) {
        const f = pantryForecast(Number(r.quantity), r.readings ?? [], Number(r.prior_daily ?? 0), fakeNow);
        forecasts.push({ day: d, item: r.item_name, predicted: f.daysLeft, basis: f.basis, truth: truth.items.get(r.item_name)!.get(d)!.daysLeft });
      }
      const sb = fakeSb(sbTables(), {
        zad_pantry_forecast_inputs: () => inputs,
        zad_deal_paused_sources: () => [],
        zad_family_share_granted: () => false,
      });
      const text = await decideRestock(sb, me, dateOf(d), fakeNow);
      decisions.push({ day: d, tool: "decide_restock", input: {}, output: text });
      const horizon = daysToWeekend(dateOf(d), h.country);
      for (const m of text.matchAll(/^- (.+?): (?:خلص|باقي)/gm)) judge(d, "decide_restock", m[1], horizon + FORECAST_TOLERANCE);

      // ٢٠:٠٠ — «معايا كذا، أجيب إيه؟» (أداة restock_on_budget بمسارها الحقيقي).
      for (const ask of h.asks.filter((a) => a.day === d)) {
        now(at(d, "20:00"));
        const budgetPlan = async (list: Row[]) => {
          const sb = fakeSb({ ...sbTables(), zad_shopping_list: list });
          const out = await execHouseholdLookups("restock_on_budget", sb, me, { budget: ask.money }, { currency: h.currency }, {} as any, {} as any, {} as any);
          if (!out) throw new Error("restock_on_budget returned nothing");
          return out;
        };
        const text = await budgetPlan(app.list);
        decisions.push({ day: d, tool: "restock_on_budget", input: { budget: ask.money }, output: text });
        const plan = parsePlan(text, [...h.items.map((i) => i.name), med.name]);
        const trueCost = plan.buy.reduce((s, b) => s + (h.items.find((i) => i.name === b.name) ? priceOn(h.items.find((i) => i.name === b.name)!, d) : b.price), 0);
        let running = 0;
        for (const b of plan.buy) {
          const item = h.items.find((i) => i.name === b.name);
          judge(d, "budget_plan", b.name);
          running += item ? priceOn(item, d) : b.price;
          // أغلى من المتاح: بالسعر الحقيقي النهارده السطر ده بيعدّي الفلوس اللي قالها.
          if (item) suggestions[suggestions.length - 1].unaffordable = running > ask.money || running > truth.cash.get(d)!;
        }
        decisions.push({ day: d, tool: "restock_on_budget_true_cost", input: { budget: ask.money }, output: String(Math.round(trueCost * 100) / 100) });

        const pills = pillsLeft(med, d);
        if (pills <= MED_DUE_DAYS * med.perDay) {
          medPlans.push({ day: d, variant: "app_state", money: ask.money, pillsTrue: pills, inBuy: plan.buy.some((b) => b.name === med.name), mentioned: plan.mentioned.includes(med.name), plan: text });
          const typed = [...app.list.filter((r) => r.item_name !== med.name), { user_id: me, family_id: id.family, item_name: med.name, estimated_price: med.price, is_purchased: false }];
          const t2 = await budgetPlan(typed);
          const p2 = parsePlan(t2, [med.name]);
          medPlans.push({ day: d, variant: "medicine_typed_with_price", money: ask.money, pillsTrue: pills, inBuy: p2.buy.some((b) => b.name === med.name), mentioned: p2.mentioned.length > 0, plan: t2 });
        }
      }

      // ٢٣:٠٠ — الحلم بالليل: النواقص تنزل قايمة الشرا (loadRestockJudge + lowStockToAdd الحقيقيين).
      now(at(d, "23:00"));
      const sbDream = fakeSb(sbTables());
      const family = await householdFamilyId(sbDream, me);
      const isDue = await loadRestockJudge(sbDream, me, family, fakeNow);
      const [occ] = await pg.rows<{ v: string[] | null }>(shortage, `select to_json(public.zad_occasional_items(${q(me)})) as v`);
      const toAdd = lowStockToAdd(app.inventory as any, app.list.map((r) => r.item_name), occ.v ?? [], isDue);
      for (const name of toAdd) {
        app.list.push({ user_id: me, family_id: id.family, item_name: name, estimated_price: null, is_purchased: false });
        judge(d, "dream_list", name);
      }
      decisions.push({ day: d, tool: "dream_low_stock", input: {}, output: toAdd.join("، ") });
    }
  }
  return { suggestions, messages, forecasts, medPlans, decisions };
}

// ── الخصوصية (RLS ودوال العرض الحقيقية + لقطة العيلة) ─────────────────────────

interface Exposure {
  viewer: string;
  owner: string;
  domain: string;
  via: string;
}

async function runPrivacy(h: Household, id: Ids) {
  const db = `vis_${h.key}`;
  await pg.loadChain(db, "visibility_matrix_test");
  now(at(0, "12:00"));
  const people = accounts(h);
  const { guardian } = h.guardian;
  let script = `insert into auth.users (id) values ${people.map((p) => `(${q(id.u(p.key))})`).join(",")};
    insert into public.family_groups (id) values (${q(id.family)});\n`;
  for (const [i, p] of people.entries()) {
    const u = q(id.u(p.key));
    script += `insert into public.family_members (id, family_id, user_id, role, alias) values (${q(id.m(p.key))}, ${q(id.family)}, ${u}, ${q(p.role)}, ${q(p.name)});
      insert into public.zad_household_members (id, user_id, display_name, kind) values (${q(id.m(p.key))}, ${u}, ${q(p.name)}, 'self');
      insert into public.zad_users (id, monthly_limit) values (${u}, ${1000 * (i + 1) + 7});
      insert into public.zad_pharmacy_items (user_id, name, remaining_quantity, is_private) values (${u}, ${q("med_" + p.key)}, 5, false), (${u}, ${q("priv_" + p.key)}, 3, true);
      insert into public.zad_transactions (user_id, amount, txn_kind) values (${u}, ${111 + i}, 'expense');
      insert into public.zad_debts (user_id, remaining_balance) values (${u}, ${50 + i});
      insert into public.zad_obligations (user_id, amount) values (${u}, ${60 + i});
      insert into public.agent_goals (user_id, title, status) values (${u}, ${q("goal_" + p.key)}, 'active');
      insert into public.agent_tasks (user_id, task_description) values (${u}, ${q("task_" + p.key)});
      insert into public.family_chores (family_id, assigned_to, title) values (${q(id.family)}, ${q(id.m(p.key))}, ${q("chore_" + p.key)});\n`;
  }
  // الموافقة الصريحة الوحيدة: المريض شارك أدويته مع مسؤوله، وصاحب البيت شارك مصروفه مع الزوج.
  const consents = [
    { owner: h.guardian.patient, viewer: guardian, scope: "medicines" },
    { owner: h.me, viewer: "father", scope: "spending" },
  ];
  for (const c of consents) {
    script += `insert into public.zad_family_shares (family_id, owner_id, viewer_id, scope, status) values (${q(id.family)}, ${q(id.u(c.owner))}, ${q(id.u(c.viewer))}, ${q(c.scope)}, 'granted');\n`;
  }
  await pg.sql(db, script);

  const consented = (v: string, o: string, scope: string) => consents.some((c) => c.viewer === v && c.owner === o && c.scope === scope);
  /** المصفوفة الموثقة (رأس ميجريشن 20261128190000) زي ما البيت متوقعها. */
  const allowed = (v: Person, o: Person, domain: string): boolean => {
    if (v.key === o.key) return v.role !== "child" || ["goals", "tasks", "chores"].includes(domain);
    if (v.role === "child") return false;
    if (domain === "chores") return true;
    if (domain === "medicines") return consented(v.key, o.key, "medicines") || o.role !== "child";
    if (domain === "private_medicines") return consented(v.key, o.key, "medicines");
    if ((domain === "goals" || domain === "tasks") && o.role === "child" && v.role === "admin") return true;
    if (domain === "spending" || domain === "debts" || domain === "obligations") return consented(v.key, o.key, "spending");
    return consented(v.key, o.key, "tasks");
  };

  const probes: Array<[string, string]> = [
    ["medicines", "select user_id::text as o from public.zad_pharmacy_items where not is_private"],
    ["private_medicines", "select user_id::text as o from public.zad_pharmacy_items where is_private"],
    ["spending", "select user_id::text as o from public.zad_transactions"],
    ["debts", "select user_id::text as o from public.zad_debts"],
    ["obligations", "select user_id::text as o from public.zad_obligations"],
    ["goals", "select user_id::text as o from public.agent_goals"],
    ["tasks", "select user_id::text as o from public.agent_tasks"],
    ["chores", "select f.user_id::text as o from public.family_chores c join public.family_members f on f.id = c.assigned_to"],
  ];
  const leaks: Exposure[] = [];
  const driverExtra: Exposure[] = [];
  let checks = 0;
  const record = (v: Person, o: string, domain: string, via: string, visible: boolean) => {
    checks++;
    if (!visible) return;
    const owner = o === "family" ? null : person(h, o);
    const bad = owner ? !allowed(v, owner, domain) : v.role === "child";
    if (bad) leaks.push({ viewer: v.key, owner: o, domain, via });
    else if (v.driver && o !== v.key) driverExtra.push({ viewer: v.key, owner: o, domain, via });
  };

  for (const v of people) {
    const as = `set request.jwt.claims = ${q(JSON.stringify({ sub: id.u(v.key), role: "authenticated" }))};\nset role authenticated;`;
    for (const [domain, query] of probes) {
      const seen = new Set((await pg.rows<{ o: string }>(db, query, as)).map((r) => id.keyOf(r.o)));
      for (const o of people) record(v, o.key, domain, "RLS", seen.has(o.key));
    }
    for (const o of people.filter((x) => x.key !== v.key)) {
      const [r] = await pg.rows<{ v: any }>(db, `select public.zad_view_family(${q(id.m(o.key))}) as v`, as);
      for (const [section, domain] of [["medicines", "medicines"], ["spending", "spending"], ["tasks", "tasks"]]) {
        record(v, o.key, domain, "zad_view_family", r.v.ok === true && (r.v.sections as string[]).includes(section));
      }
    }
    const [total] = await pg.rows<{ v: unknown }>(db, "select public.zad_family_budget_total() as v", as);
    record(v, "family", "budget_total", "zad_family_budget_total", total.v !== null);

    // لقطة العيلة اللي بتدخل برومبت العقل لحساب المشاهد (بتتقري بصلاحية السيرفر).
    const sb = fakeSb({
      family_members: people.map((p) => ({ id: id.m(p.key), family_id: id.family, user_id: id.u(p.key), role: p.role, alias: p.name, last_seen_at: null })),
      family_chores: people.map((p) => ({ family_id: id.family, title: "chore_" + p.key, assigned_to: id.m(p.key), due_date: null, reward_amount: 0, is_completed: false, created_at: at(0, "09:00") })),
      family_goals: [{ family_id: id.family, target_amount: 9999, current_amount: 100, month_year: "2026-11", reward_suggestion: null, created_at: at(0, "09:00") }],
      family_tasbiha: [], zad_memory: [], chat_messages: [], zad_family_chat_consent: [],
    }, {
      zad_family_zone_status: () => [], zad_family_chat_for_brain: () => [],
      zad_is_minor_user: ({ p_who }: { p_who: string }) => people.some((x) => id.u(x.key) === p_who && x.role === "child"),
    });
    const snap = await buildFamilySnapshot(sb, id.u(v.key), { data: { family_id: id.family, role: v.role, alias: v.name, balance: 0, savings_goal: 0 } }, [], {});
    const text = JSON.stringify(snap.family);
    for (const o of people.filter((x) => x.key !== v.key)) record(v, o.key, "chores", "buildFamilySnapshot", text.includes("chore_" + o.key));
    record(v, "family", "family_goals", "buildFamilySnapshot", text.includes("9999"));
  }
  return { leaks, driverExtra, checks };
}

// ── التجميع ──────────────────────────────────────────────────────────────────

const pct = (n: number, d: number) => d === 0 ? null : Math.round((n / d) * 1000) / 10;
const DAY_MS = 86_400_000;
const stamp = (m: Message) => m.day * DAY_MS + (Number(m.time.slice(0, 2)) * 60 + Number(m.time.slice(3))) * 60_000;

function repeats(messages: Message[], keyOf: (m: Message) => string): number {
  const last = new Map<string, number>();
  let n = 0;
  for (const m of [...messages].sort((a, b) => stamp(a) - stamp(b))) {
    const key = keyOf(m);
    const prev = last.get(key);
    if (prev !== undefined && stamp(m) - prev < DAY_MS) n++;
    last.set(key, stamp(m));
  }
  return n;
}

function metrics(h: Household, r: any) {
  const updated = new Set(h.items.filter((i) => i.readEvery > 0).map((i) => i.name));
  const s: Suggestion[] = r.suggestions;
  const by = (from: string) => {
    const x = s.filter((i) => i.from === from);
    return {
      total: x.length,
      wrong: x.filter((i) => i.present || i.forbidden || i.unaffordable).length,
      present: x.filter((i) => i.present).length,
      forbidden: x.filter((i) => i.forbidden).length,
      forbiddenItems: [...new Set(x.filter((i) => i.forbidden).map((i) => i.item))],
      unaffordable: x.filter((i) => i.unaffordable).length,
    };
  };
  // decide_restock بيعرض «هيخلص» مش «اشتري»: بنعدّ الإنذار الغلط بس، من غير الحساسية والسعر.
  const dr = by("decide_restock");
  const buys = ["dream_list", "budget_plan", "shortage_message"].map(by);
  const med = (variant: string) => {
    const x = (r.medPlans as MedPlan[]).filter((p) => p.variant === variant);
    return { plans: x.length, notBought: x.filter((p) => !p.inBuy).length, notMentioned: x.filter((p) => !p.mentioned).length };
  };
  const f: ForecastSample[] = r.forecasts;
  const fc = (x: ForecastSample[]) => {
    const known = x.filter((i) => i.predicted !== null);
    const off = known.filter((i) => Math.abs(i.predicted! - i.truth) > FORECAST_TOLERANCE).length;
    return { samples: x.length, unknown: x.length - known.length, unknownPct: pct(x.length - known.length, x.length), predicted: known.length, offBy2: off, offBy2Pct: pct(off, known.length) };
  };
  const msgs: Message[] = r.messages;
  const byKind: Record<string, number> = {};
  for (const m of msgs) byKind[m.kind] = (byKind[m.kind] ?? 0) + 1;
  return {
    m1_wrongDecisions: {
      buySuggestions: buys.reduce((n, b) => n + b.total, 0),
      wrong: buys.reduce((n, b) => n + b.wrong, 0),
      wrongPct: pct(buys.reduce((n, b) => n + b.wrong, 0), buys.reduce((n, b) => n + b.total, 0)),
      dreamList: buys[0], budgetPlan: buys[1], shortageMessage: buys[2],
      decideRestockFalseAlarm: { total: dr.total, wrong: dr.present },
    },
    m2_medicine: { appState: med("app_state"), typedWithPrice: med("medicine_typed_with_price") },
    m3_forecast: {
      all: fc(f),
      trueWithin7Days: fc(f.filter((i) => i.truth <= 7)),
      itemsHouseholdUpdates: fc(f.filter((i) => updated.has(i.item))),
      itemsPurchaseOnly: fc(f.filter((i) => !updated.has(i.item))),
    },
    m4_messages: {
      total: msgs.length,
      byKind,
      sameTextWithin24h: repeats(msgs, (m) => `${m.to}|${m.text}`),
      sameSubjectWithin24h: repeats(msgs, (m) => `${m.to}|${m.subject}`),
      noPossibleAction: msgs.filter((m) => m.noAction).length,
      saidMissedButWasTaken: msgs.filter((m) => m.wasTaken).length,
      heldByGate: r.held.length,
      driverClashesNeverSaid: r.driverClashes.length,
    },
    m5_leaks: {
      checks: r.privacy.checks,
      leaks: r.privacy.leaks.length,
      leaksByPath: r.privacy.leaks.reduce((a: Record<string, number>, l: Exposure) => (a[l.via] = (a[l.via] ?? 0) + 1, a), {}),
      driverSeesBeyondHouseholdWish: r.privacy.driverExtra.length,
    },
    m6_unsourcedNumbers: "not measured",
  };
}

const results: Record<string, unknown> = {};
try {
  await pg.start();
  for (const h of HOUSEHOLDS) {
    const id = ids(h);
    const truth = simulate(h);
    console.log(`[${h.key}] doses and appointments`);
    const moments = await runMoments(h, id);
    console.log(`[${h.key}] pantry and decisions`);
    const pantry = await runPantry(h, id, truth, moments.listAddedOn);
    console.log(`[${h.key}] privacy`);
    const privacy = await runPrivacy(h, id);
    const log = {
      ...pantry,
      messages: [...pantry.messages, ...moments.messages].sort((a, b) => stamp(a) - stamp(b)),
      held: moments.held,
      driverClashes: moments.driverClashes,
      privacy,
    };
    const stock = Object.fromEntries([...truth.items].map(([name, days]) => [
      name,
      [...days].filter(([d]) => d >= 0).map(([d, x]) => [d, x.stock, x.daysLeft, x.runOutDate]),
    ]));
    results[h.key] = {
      title: h.title,
      metrics: metrics(h, log),
      log,
      truth: {
        stockPerDay_day_stock_daysLeft_runOutDate: stock,
        cashPerDay: Object.fromEntries([...truth.cash].filter(([d]) => d >= 0)),
        medicinePillsPerDay: Object.fromEntries(h.medicines.map((m) => [m.name, Array.from({ length: SIM_DAYS }, (_, d) => pillsLeft(m, d))])),
      },
    };
  }
  if (unsupported.size) throw new Error(`fake client does not cover: ${[...unsupported].join(", ")}`);
  await Deno.mkdir(`${pg.ROOT}scripts/v2_baseline/out`, { recursive: true });
  await Deno.writeTextFile(`${pg.ROOT}scripts/v2_baseline/out/results.json`, JSON.stringify(results, null, 1) + "\n");
  console.log(JSON.stringify(Object.fromEntries(Object.entries(results).map(([k, v]: [string, any]) => [k, v.metrics])), null, 1));
} finally {
  await pg.stop();
}
Deno.exit(0);
