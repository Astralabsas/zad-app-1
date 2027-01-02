// What a family day needs beyond its appointments: medicine and home stock that end by then, the money until payday, and
// who brings them. It only joins engines that exist (medicineRunOut, zad_pantry_runout_for, paidBefore, rescuePlan,
// freeAdult, the day solver's plan). A number is a stored row, the customer's own words (familyDaySaid.ts) or a sum of those;
// what is not known is named.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { isMinorMeshMember, type MeshMember, type ProtectedLifeBlock, resolveMemberLifeProfile } from "../_shared/familyAgentMesh.ts";
import type { FamilyOrTask, PriorityTier, TaskAssignment } from "../_shared/familyOrOptimizer.ts";
import { loadFamilyScope } from "../_shared/familyScope.ts";
import type { Slot } from "../_shared/freeAdult.ts";
import { clock } from "../_shared/or/familyDayText.ts";
import { medicineRunOut, type RunOutRow } from "../_shared/or/medicineRunOut.ts";
import { runoutOf, type RunoutRow } from "../_shared/pantryRunout.ts";
import { type Outflow, type OutflowKind, rescuePlan } from "./crisisPriority.ts";
import { isSurprise } from "./execFamilyRelay.ts";
import type { SaidNeed } from "./familyDaySaid.ts";
import { loadPaidRows, type PaidRow, paidBefore } from "./ownPurchasePrice.ts";
import { samePantryItem } from "./pantryMatch.ts";
import { sensitiveTopic } from "./sensitiveMemory.ts";
import { isVirtual } from "./familyDayPeople.ts";
import { fairnessReason, NO_LOAD, sortByFairness, type WeeklyLoad } from "./familyDayFairness.ts";
import { freeFirst, NO_OUTCOMES, type Outcomes, type Topic } from "./familyDayOutcome.ts";
import { isRepairVisit, openNotes, thingIn } from "./homeMatter.ts";
import { savedPrices } from "./webPrice.ts";

export type Home = { sender: MeshMember; members: MeshMember[] };
export type Times = ReadonlyMap<string, readonly ProtectedLifeBlock[]>;

/** A price nobody said: where from, and of which day, already in words. */
export interface Quote { price: number; source: string; on: string }

export interface DayNeed {
  kind: "medicine" | "grocery";
  name: string;
  forPerson: string | null;
  /** What the customer said it costs, else the family's own receipts or a saved web price; null when not known. */
  price: number | null;
  priceSaid?: boolean;
  /** Where `price` is from when it was not said; [other] only when the two sources are more than 20% apart. */
  quote?: Quote;
  other?: Quote;
  /** Only the customer's words have it, no record. */
  said?: boolean;
  /** The medicine's account and whether its owner closed it: they decide who else may read the name. */
  ownerId: string | null;
  hidden: boolean;
  endsOn: string;
  /** Minutes of the first dose on that day the balance does not reach; null when not known. */
  firstMissing: number | null;
  /** Who already has an open "get the medicine" task for it. */
  inCharge: string | null;
}

export interface DayNeeds {
  needs: DayNeed[];
  /** Stock beyond the few named ones that also ends by the day. */
  more: number;
  /** Facts nobody recorded. */
  missing: string[];
  /** What the family paid for its last outside ride. */
  ride: number | null;
  /** Open home matters visible to this adult (e.g. broken fridge). */
  matters: string[];
  /** Said to buy, but the home's own count says it is still there past the day: one line each, the item stays in the plan. */
  inHome?: string[];
}

/** [recorded] is set only when the customer's own amount is used instead of it. */
export interface Money { available: number | null; daysLeft: number | null; committed: number; currency: string; recorded?: number | null }

const MAX_STOCK = 3, DAY_MS = 86_400_000, PAID_DAYS = 90, APART = 1.2;
const RIDE = /[أا]وبر|uber|careem|تاكسي|taxi|indrive|ديدي|didi/i;
const q = (s: string) => `«${s}»`;
const num = (n: number) => String(Math.round(n * 100) / 100);
const sum = (xs: readonly number[]) => xs.reduce((a, b) => a + b, 0);
const meet = (a: Slot, b: Slot) => a.startMin < b.endMin && b.startMin < a.endMin;
/** The size or strength written in a name: «بنادول ٥٠٠» → 500. */
const sizes = (s: string): string[] => s.replace(/[٠-٩]/g, (d) => String(d.charCodeAt(0) - 0x660)).replace(/٫/g, ".").match(/\d+(?:\.\d+)?/g) ?? [];
/** Receipt lines of another size or strength are not this thing. */
const sameSize = (rows: readonly PaidRow[], name: string): PaidRow[] =>
  rows.map((r) => ({
    ...r,
    lines: (Array.isArray(r.lines) ? r.lines as Array<{ name?: unknown; product?: unknown }> : [])
      .filter((l) => sizes(name).every((n) => sizes(String(l?.name ?? l?.product ?? "")).includes(n))),
  }));
const GENERIC = /^(?:ال)?(?:دواء|دوا|علاج)\s+/;
/** «دوا الضغط» and «دواء الضغط» are one medicine. */
const sameNeed = (a: string, b: string) => samePantryItem(a.trim().replace(GENERIC, ""), b.trim().replace(GENERIC, ""));
const daysText = (n: number) => n === 1 ? "يوم واحد" : n === 2 ? "يومين" : `${n} ${n <= 10 ? "أيام" : "يوم"}`;

type MedRow = RunOutRow & {
  id: string; user_id: string; name: string; for_person: string | null; dose_times: string | null; is_private: boolean | null;
  category: string | null; is_recurring: boolean | null;
};
type Chore = { source_ref: string; assigned_to: string | null; is_completed: boolean; completed_at: string | null; response_status: string | null };
type Paid = { title: string | null; merchant_name: string | null; amount: number; currency: string | null };

export async function loadDayNeeds(sb: SupabaseClient, i: {
  userId: string; familyId: string; day: string; today: string; timeZone?: string; home: Home | null; currency: string;
  country?: string | null;
  /** Somebody may need an outside ride: look up the last one's price. */
  rides: boolean;
  said: readonly SaidNeed[];
}): Promise<DayNeeds> {
  const { userId, familyId, day, today, home, currency } = i;
  const found: DayNeeds = { needs: [], more: 0, missing: [], ride: null, matters: [] };
  if (day < today) return found;
  const others = (home?.members ?? []).filter((m) => m.userId !== userId && !isVirtual(m.userId));
  const [scope, meds, stock, paid, rides, matters] = await Promise.all([
    loadFamilyScope(sb, userId, familyId),
    sb.from("zad_pharmacy_items").select("id,user_id,name,for_person,dose_times,remaining_quantity,daily_dose_count,units_per_dose,is_private,category,is_recurring")
      .in("user_id", [userId, ...others.map((m) => m.userId)]).limit(200),
    sb.rpc("zad_pantry_runout_for", { p_user: userId }),
    loadPaidRows(sb, userId),
    i.rides
      ? sb.from("zad_transactions").select("title,merchant_name,amount,currency").eq("user_id", userId).eq("is_expense", true)
        .gte("created_at", new Date(Date.now() - 90 * DAY_MS).toISOString()).order("created_at", { ascending: false }).limit(300)
      : { data: [], error: null },
    i.timeZone ? openNotes(sb, userId, i.timeZone, Date.now()).catch(() => [] as string[]) : Promise.resolve([] as string[]),
  ]);
  found.matters = matters;
  if (meds.error) found.missing.push("أدوية البيت");
  if (stock.error) found.missing.push("مخزن البيت");
  // What the customer says ran out is needed, whatever the count says; a recorded one keeps its owner and its privacy.
  const spoken = (n: Pick<DayNeed, "kind" | "name">) => i.said.find((s) => s.kind === n.kind && sameNeed(s.name, n.name));
  const fromWords = (s: SaidNeed, row?: MedRow): DayNeed => ({
    kind: s.kind, name: s.name, forPerson: s.forPerson ?? row?.for_person ?? null, price: null, said: true, ownerId: row?.user_id ?? null,
    hidden: row?.is_private === true, endsOn: day, firstMissing: null, inCharge: null,
  });

  const due: Array<DayNeed & { id: string }> = [], noCount: string[] = [];
  for (const m of (meds.data ?? []) as MedRow[]) {
    const hidden = m.is_private === true;
    // No schedule: nothing says when it ends. Another member's medicine passes the family gate first.
    if (!(Number(m.daily_dose_count) > 0) || !scope.can(m.user_id, "medicines", { medicinePrivate: hidden })) continue;
    // An antibiotic that ends is a course that is done, not something to buy again (the same rule as awareBrain.ts).
    if (m.category === "مضاد حيوي" && m.is_recurring !== true) continue;
    if (m.remaining_quantity === null) { noCount.push(`رصيد ${q(m.name)}`); continue; }
    const out = medicineRunOut(m, today);
    if (!out || out.runOutDate > day) continue;
    const covered = Math.floor((out.remaining - out.daysLeft * out.dailyUnits) / (Number(m.units_per_dose) > 0 ? Number(m.units_per_dose) : 1));
    const doses = String(m.dose_times ?? "").split(",").flatMap((t) => {
      const h = /^\s*([01]?\d|2[0-3]):([0-5]\d)/.exec(t);
      return h ? [Number(h[1]) * 60 + Number(h[2])] : [];
    }).sort((a, b) => a - b);
    due.push({
      id: m.id, kind: "medicine", name: m.name, forPerson: m.for_person ?? others.find((o) => o.userId === m.user_id)?.alias ?? null,
      price: null, ownerId: m.user_id, hidden, endsOn: out.runOutDate, firstMissing: out.daysKnown ? doses[covered] ?? null : null, inCharge: null,
    });
  }
  for (const s of i.said) {
    if (s.kind !== "medicine" || due.some((n) => sameNeed(n.name, s.name))) continue;
    const row = ((meds.data ?? []) as MedRow[]).find((m) =>
      sameNeed(m.name, s.name) && scope.can(m.user_id, "medicines", { medicinePrivate: m.is_private === true })
    );
    due.push({ ...fromWords(s, row), id: row?.id ?? "" });
  }
  found.missing.push(...noCount.slice(0, 3));

  // The refill chain (medicineTask.ts) may already have asked somebody, or the medicine came in the last three days.
  const ids = due.flatMap((n) => n.id ? [n.id] : []);
  const tasks = ids.length && familyId
    ? await sb.from("family_chores").select("source_ref,assigned_to,is_completed,completed_at,response_status").eq("family_id", familyId)
      .eq("source_kind", "medicine_refill").in("source_ref", ids)
    : { data: [], error: null };
  // Not knowing is said, so a second task is never sent in silence.
  if (tasks.error) found.missing.push("مهام الدوا المفتوحة عند حد تاني");
  const chores = (tasks.data ?? []) as Chore[];
  for (const { id, ...need } of due) {
    const mine = chores.filter((c) => c.source_ref === id);
    if (!spoken(need) && mine.some((c) => c.is_completed && Date.parse(c.completed_at ?? "") > Date.now() - 3 * DAY_MS)) continue;
    const open = mine.find((c) => !c.is_completed && c.response_status !== "rejected");
    const who = open && [home?.sender, ...others].find((m) => m?.memberId === open.assigned_to);
    found.needs.push({ ...need, inCharge: !open ? null : who?.userId === userId ? "إنت" : who?.alias ?? "حد من البيت" });
  }

  // «prior» is a general habit, not this home's own use, so it is not a reason to send anybody.
  const ends = new Map<string, DayNeed & { left: number }>();
  for (const r of (stock.data ?? []) as RunoutRow[]) {
    const out = runoutOf(r);
    if (!out || out.confidence === "prior" || ends.has(r.item_name)) continue;
    const endsOn = new Date(Date.parse(`${today}T00:00:00Z`) + Math.floor(out.daysLeft) * DAY_MS).toISOString().slice(0, 10);
    if (endsOn > day) continue;
    ends.set(r.item_name, {
      kind: "grocery", name: r.item_name, forPerson: null, price: null, ownerId: null, hidden: false, endsOn, firstMissing: null,
      inCharge: null, left: out.daysLeft,
    });
  }
  for (const s of i.said) if (s.kind === "grocery" && ![...ends.values()].some((n) => sameNeed(n.name, s.name))) ends.set(s.name, { ...fromWords(s), left: 0 });
  // What the customer named comes first and is never one of the unnamed «more».
  const first = (n: DayNeed) => spoken(n) ? 0 : 1;
  const items = [...ends.values()].sort((a, b) => first(a) - first(b) || a.left - b.left || a.name.localeCompare(b.name));
  const named = Math.max(MAX_STOCK, items.filter((n) => spoken(n)).length);
  found.needs.push(...items.slice(0, named).map(({ left: _left, ...n }) => n));
  found.more = Math.max(0, items.length - named);

  // Said, then paid, then a saved web price.
  const unsaid = found.needs.filter((n) => (spoken(n)?.price ?? null) === null);
  const web = await savedPrices(sb, {
    country: i.country, currency,
    medicines: unsaid.filter((n) => n.kind === "medicine").map((n) => n.name),
    groceries: unsaid.filter((n) => n.kind === "grocery").map((n) => n.name),
  });
  const recent = paid.filter((r) => Date.parse(r.created_at ?? "") >= Date.now() - PAID_DAYS * DAY_MS);
  const on = (at: string) => new Date(at).toLocaleDateString("ar-EG-u-nu-latn", { day: "numeric", month: "long", timeZone: i.timeZone });
  for (const s of i.said) {
    if (s.kind !== "grocery") continue;
    const rows = ((stock.data ?? []) as RunoutRow[]).filter((r) => sameNeed(r.item_name, s.name)).flatMap((r) => runoutOf(r) ?? []);
    if (!rows.length || rows.some((o) => o.confidence === "prior")) continue;
    const at = new Date(Date.parse(`${today}T00:00:00Z`) + Math.floor(Math.min(...rows.map((o) => o.daysLeft))) * DAY_MS).toISOString();
    if (at.slice(0, 10) > day) found.inHome = [...found.inHome ?? [], `${q(s.name)} لسه موجود في البيت لحد ${on(at)} تقريباً`];
  }
  found.needs = found.needs.map((n) => {
    const said = spoken(n)?.price ?? null;
    if (said !== null) return { ...n, price: said, priceSaid: true };
    const own = paidBefore(sameSize(recent, n.name), n.name, 0, currency), net = web.get(n.name);
    const [first, second] = [
      own && { price: own.price, source: "بآخر سعر دفعتوه", on: on(own.at!) },
      net && { price: net.price, source: `من ${net.shop}`, on: on(net.at) },
    ].filter((q): q is Quote => !!q);
    if (!first) return n;
    // Far apart: the plan counts the higher one and says the other.
    if (!second || Math.max(first.price, second.price) <= Math.min(first.price, second.price) * APART) return { ...n, price: first.price, quote: first };
    const [high, low] = second.price > first.price ? [second, first] : [first, second];
    return { ...n, price: high.price, quote: high, other: low };
  });

  const ride = ((rides.data ?? []) as Paid[]).find((t) =>
    RIDE.test(`${t.title ?? ""} ${t.merchant_name ?? ""}`) && Number(t.amount) > 0 && (!t.currency || t.currency === currency)
  );
  found.ride = ride ? Number(ride.amount) : null;
  return found;
}

const CLOSED = "حاجة للبيت";
/** The money lines do not name a surprise or a medicine its owner closed. */
export const closedName = (n: DayNeed) => n.hidden || isSurprise(n.name) ? CLOSED : null;

/** What the solver may spend on appointments: what the needs leave, and never less than the ones that cannot wait. */
export function headroom(available: number, needs: readonly DayNeed[], tasks: readonly FamilyOrTask[]): number {
  const must = sum(tasks.filter((t) => t.priorityTier !== "routine_outing").map((t) => t.estimatedCost ?? 0));
  return Math.max(available - sum(needs.map((n) => n.price ?? 0)), must);
}

/** A dose is not a reason not to go. */
const awake = (times: Times): Times => new Map([...times].map(([id, b]) => [id, b.filter((x) => x.reason !== "meds")] as const));

/** Every minute an adult is taken: their own rest and doses, their appointments, and the ones they take a child to. */
export function busySlots(ids: readonly string[], tasks: readonly FamilyOrTask[], times: Times): Record<string, Slot[]> {
  return Object.fromEntries(ids.map((id) => [id, [
    ...(times.get(id) ?? []), ...tasks.filter((t) => t.ownerUserId === id || t.participantUserIds?.includes(id)),
  ].map(({ startMin, endMin }) => ({ startMin, endMin }))]));
}

/** Time the customer said is taken. «quiet» is not a rule of the solver, so a doctor is never postponed for it. */
export const saidBusy = (times: Times, id: string, at: Slot) => (times.get(id) ?? []).some((b) => b.reason === "quiet" && meet(b, at));

interface Person { userId: string; alias: string | null; minor: boolean; elder: boolean }
const people = (home: Home | null, me: string): Person[] =>
  !home ? [{ userId: me, alias: null, minor: false, elder: false }] : [home.sender, ...home.members.filter((m) => m.userId !== home.sender.userId)]
    .map((m) => ({
      userId: m.userId, alias: m.alias ?? m.label ?? null, minor: isMinorMeshMember(m), elder: resolveMemberLifeProfile(m).ageGroup === "elder",
    }));

/** A child or an elder with an appointment, while one adult has the family car and the home has no driver. */
export interface Ride { task: FamilyOrTask; /** null: an outside ride. */ who: Person | null }

/** Whoever has the car takes them if free then, and is taken at that hour; else an outside ride. */
export function planRides(i: {
  tasks: readonly FamilyOrTask[]; home: Home; times: Times; refused: ReadonlySet<string>;
  /** The member who has the car; null when it is with somebody else. */
  holder: string | null;
}): Ride[] {
  const me = i.home.sender.userId, all = people(i.home, me);
  // Nobody can be asked without a name.
  const holder = all.find((p) => p.userId === i.holder && !p.minor && !i.refused.has(p.userId) && (p.alias || p.userId === me));
  const tasks = [...i.tasks], rides: Ride[] = [];
  for (const [n, t] of tasks.entries()) {
    const who = t.id.startsWith("appt:") && all.find((p) => p.userId === t.participantUserIds?.[0]);
    // Whoever has the car needs nobody to take them.
    if (!who || !(who.minor || who.elder) || who.userId === i.holder) continue;
    const taken = holder && busySlots([holder.userId], tasks.filter((x) => x !== t), awake(i.times))[holder.userId].some((b) => meet(b, t));
    if (holder && !taken) tasks[n] = { ...t, ownerUserId: holder.userId };
    rides.push({ task: tasks[n], who: holder && !taken ? holder : null });
  }
  return rides;
}

/** The ride as the driver may read it: a surprise keeps its title. */
export const ridePart = ({ task: t }: Ride) => `توصيل ${t.subjectName}${isSurprise(t.title) ? "" : ` لـ${q(t.title)}`} الساعة ${clock(t.startMin)} بالعربية`;

export interface Errand {
  needs: DayNeed[];
  /** null: no adult is free that day. */
  who: Person | null;
  /** The outing it joins, or its own hour. */
  after: FamilyOrTask | null;
  startMin: number;
  /** Another adult who could go, for the other option. */
  other: { who: Person; startMin: number } | null;
  /** Why this one, when the week behind them decided it. */
  fairReason?: string | null;
}

const OPEN = 10 * 60, CLOSE = 21 * 60, ERRAND_MIN = 45;

/** One errand for everything: an adult already out, else the first hour an adult is free. An elder only when no one else can. */
export function planErrand(i: {
  needs: readonly DayNeed[]; tasks: readonly FamilyOrTask[]; assignments: readonly TaskAssignment[]; me: string; home: Home | null; times: Times;
  refused: ReadonlySet<string>; nowMin: number; load?: WeeklyLoad; outcomes?: Outcomes;
}): Errand | null {
  const needs = i.needs.filter((n) => !n.inCharge);
  if (!needs.length) return null;
  const load = i.load ?? NO_LOAD, outcomes = i.outcomes ?? NO_OUTCOMES;
  const medicine = needs.some((n) => n.kind === "medicine"), topic: Topic = medicine ? "medicine" : "errand";
  // Nobody can be asked without a name.
  const all = people(i.home, i.me), adults = all.filter((p) => !p.minor && !i.refused.has(p.userId) && (p.alias || p.userId === i.me));
  const kids = new Set(all.filter((p) => p.minor).map((p) => p.userId));
  const kept = i.tasks.flatMap((t) => {
    const a = i.assignments.find((x) => x.taskId === t.id);
    return !a || a.action === "defer" ? [] : [{ ...t, startMin: a.assignedStartMin, endMin: a.assignedEndMin }];
  });
  const busy = busySlots(adults.map((p) => p.userId), kept, awake(i.times));
  // Work is not an outing to add to, a surprise must not show in anybody's part, and the stop must be free of next events or busy hours.
  const open = (m: number) => m > i.nowMin && m >= OPEN - 60 && m <= CLOSE;
  const out = kept.filter((t) => t.id.startsWith("appt:") && t.priorityTier !== "work_commitment" && !isSurprise(t.title) && open(t.endMin))
    .sort((a, b) => a.startMin - b.startMin).flatMap((t) => {
      const kid = kids.has(t.participantUserIds?.[0] ?? "");
      // The owner is whoever goes: the adult themselves, or the one who takes the child.
      const id = t.participantUserIds ? t.ownerUserId : t.subjectName ? "" : i.me;
      const who = adults.find((p) => p.userId === id);
      const stop: Slot = { startMin: t.endMin, endMin: t.endMin + ERRAND_MIN };
      const elsewhere = kid && (saidBusy(i.times, id, t) || kept.some((o) => o !== t && o.ownerUserId === id && meet(o, t)));
      const stopBlocked = who ? (busy[who.userId] ?? []).some((b) => meet(b, stop)) : true;
      return who && !elsewhere && !stopBlocked ? [{ who, after: t, startMin: t.endMin }] : [];
    });
  const trip = (from: readonly Person[], week: WeeklyLoad, past: Outcomes) => {
    const fair = sortByFairness(from, week, past, topic);
    for (let m = Math.max(OPEN, Math.ceil(i.nowMin / 60) * 60); m + ERRAND_MIN <= CLOSE; m += 60) {
      const free = freeFirst({ startMin: m, endMin: m + ERRAND_MIN }, "", fair, busy, past, topic);
      if (free) return { who: fair.find((p) => p.userId === free.userId)!, after: null, startMin: m };
    }
    return null;
  };
  // A medicine is due by the first dose it does not cover.
  const due = Math.min(1440, ...needs.filter((n) => n.kind === "medicine").map((n) => n.firstMissing ?? 1440));
  // A medicine goes with the first outing; anything else may wait for whoever carried less this week.
  const first = (from: readonly Person[], week: WeeklyLoad, past: Outcomes) => {
    const ranked = sortByFairness(out.filter((o) => from.includes(o.who)).map((o) => ({ ...o, userId: o.who.userId })), medicine ? NO_LOAD : week, past, topic);
    // What happened last time never moves a medicine's hour: it only chooses between two at the same one.
    const went = (medicine ? ranked.toSorted((a, b) => a.startMin - b.startMin) : ranked)
      .map(({ who, after, startMin }) => ({ who, after, startMin })).at(0);
    // An outing that lands after the dose loses to a trip of its own that makes it: the saved trip is not worth the missed dose.
    const alone = medicine && went && went.startMin + ERRAND_MIN > due ? trip(from, week, past) : null;
    return alone && alone.startMin + ERRAND_MIN <= due ? alone : went ?? trip(from, week, past);
  };
  // Somebody who could not the last two times goes only when nobody else can.
  const pick = (from: readonly Person[], week: WeeklyLoad, past: Outcomes) => {
    const all = first(from, week, past), fresh = first(from.filter((p) => !past.heldBack(p.userId, topic)), week, past);
    return fresh && (!medicine || fresh.startMin === all?.startMin) ? fresh : all;
  };
  const nonElders = adults.filter((p) => !p.elder);
  const choose = (week: WeeklyLoad, past = outcomes) => pick(nonElders, week, past) ?? pick(adults, week, past);
  const best = choose(load), anyWeek = choose(NO_LOAD), anyPast = choose(load, NO_OUTCOMES);
  // Said only when the week really changed who goes. That last time did is never said: it would be about whoever could not.
  const fairReason = best && anyWeek && best.who === anyPast?.who && best.who !== anyWeek.who ? fairnessReason(best.who, anyWeek.who, i.me) : null;
  return { needs, who: null, after: null, startMin: 0, ...best, other: trip(nonElders.filter((p) => p !== best?.who), load, outcomes), fairReason };
}

/** The errand as the one who goes may read it: a medicine closed to them is only «حاجة للبيت». */
export async function errandPart(sb: SupabaseClient, familyId: string, e: Errand & { who: Person }): Promise<string> {
  const scope = await loadFamilyScope(sb, e.who.userId, familyId).catch(() => null);
  // A medicine only the caller's words have may be the one they closed, under another name: it goes without its name too.
  const closed = (n: DayNeed) =>
    isSurprise(n.name) || sensitiveTopic(n.name) !== null || (n.ownerId === null ? n.kind === "medicine" && !n.forPerson : !scope?.can(n.ownerId, "medicines", { medicinePrivate: n.hidden }));
  const names = e.needs.map((n) => closed(n) ? "حاجة للبيت" : q(n.name));
  return `مشوار ${e.after ? "في السكة" : `الساعة ${clock(e.startMin)}`}: ${[...new Set(names)].join("، ")}`;
}

const KIND: Readonly<Record<PriorityTier, OutflowKind>> = {
  emergency_health: "medicine", fixed_critical: "medicine", work_commitment: "transport", routine_outing: "other",
};

/** What the caller reads beside the solver's plan: the money clash, the errand, the money before and after, why, the other option, what is missing. */
export function dayLines(i: {
  day: string; me: string; money: Money; found: DayNeeds; errand: Errand | null; tasks: readonly FamilyOrTask[]; assignments: readonly TaskAssignment[];
  rides: readonly Ride[]; /** «مع ماما» or «معاك». */ car: string;
}): { clash: string[]; plan: string[]; after: string[] } {
  const { found, errand, tasks, assignments } = i, { available, currency, recorded } = i.money, outside = i.rides.filter((r) => !r.who);
  const cur = currency ? ` ${currency}` : "", task = (a: TaskAssignment) => tasks.find((t) => t.id === a.taskId);
  // Where each price is from, said right after its amount.
  const from = new Map<Outflow, string>();
  const bought: Outflow[] = [
    ...found.needs.flatMap((n) => {
      if (n.price === null) return [];
      const o: Outflow = { name: closedName(n) ?? n.name, amount: n.price, kind: n.kind }, { quote: a, other: b } = n;
      if (a) from.set(o, ` ${a.source} (${a.on}${b ? `، و${num(b.price)} ${b.source} يوم ${b.on}` : ""})`);
      return [o];
    }),
    ...outside.flatMap((r) => {
      if (found.ride === null) return [];
      const o: Outflow = { name: `توصيلة ${r.task.subjectName}`, amount: found.ride, kind: "transport" };
      from.set(o, " بآخر سعر");
      return [o];
    }),
  ];
  const spend = [...bought, ...assignments.filter((a) => a.totalCost > 0).map((a) => ({ name: a.taskTitle, amount: a.totalCost, kind: KIND[a.priorityTier] }))];
  const spent = sum(spend.map((o) => o.amount)), asked = sum([...bought.map((o) => o.amount), ...tasks.map((t) => t.estimatedCost ?? 0)]);
  const left = available === null ? null : available - spent;
  /** [sourced] once in the line: the lists that repeat a price leave its source out. */
  const list = (xs: readonly Outflow[], sourced = true) => xs.map((o) => `${o.name} ${num(o.amount)}${sourced ? from.get(o) ?? "" : ""}`).join(" + ");
  const until = i.money.daysLeft === null ? "" : ` لحد القبض (${daysText(i.money.daysLeft)})`;

  const waits = assignments.find((a) => a.action === "defer" && (task(a)?.estimatedCost ?? 0) > 0 && !task(a)?.needsDriver);
  const trip = assignments.find((a) => a.action !== "keep" && task(a)?.needsDriver);
  const fixed = trip && tasks.find((t) => t.needsDriver && !t.reschedulable && t.id !== trip.taskId);
  const missing = [
    ...found.needs.filter((n) => n.price === null).map((n) => `سعر ${closedName(n) ?? q(n.name)}`), ...found.missing,
    ...((trip || outside.length) && found.ride === null ? ["سعر التوصيلة الخارجية"] : []),
    ...(available === null && (asked > 0 || found.needs.length) ? ["ميزانية الشهر"] : []),
  ];

  const on = (p: Person) => p.userId === i.me ? "عليك إنت" : `على ${p.alias ?? "فرد من البيت"}`;
  const plan: string[] = [], why: string[] = [], after: string[] = [];
  const fare = found.ride === null ? " (سعرها مش متسجّل عندي)" : ` (آخر مرة ${num(found.ride)}${cur})`;
  for (const { task: t, who } of i.rides) {
    plan.push(`توصيل ${t.subjectName} لـ${q(t.title)} الساعة ${clock(t.startMin)} ${who ? `${on(who)} بالعربية` : `بتوصيلة خارجية${fare}`}`);
  }
  const names = (errand?.needs ?? []).map((n) => q(n.name) + (n.forPerson ? ` (${n.forPerson})` : "")).join(" و");
  if (errand) {
    const early = errand.who && errand.needs.some((n) => n.kind === "medicine" && (n.endsOn < i.day || (n.firstMissing ?? 1440) < errand.startMin));
    const when = errand.after ? `في السكة بعد ${q(errand.after.title)} (${clock(errand.startMin)})` : `الساعة ${clock(errand.startMin)}`;
    plan.push(
      (errand.who ? `${names}: مشوار واحد ${on(errand.who)} ${when}` : `${names}: محدش فاضي له في اليوم ده، اطلبوه توصيل للبيت`) +
        (early ? "، ورصيد الدوا بيخلص قبلها فالأحسن يتجاب بدري عن كده" : "") + (found.more ? `، وفي البيت ${num(found.more)} حاجات تانية قربت تخلص` : ""),
    );
  }
  plan.push(...found.inHome ?? []);
  for (const n of found.needs) if (n.inCharge) plan.push(`${q(n.name)}: مهمته مفتوحة أصلاً عند ${n.inCharge}، فمش هتتبعت تاني`);
  for (const note of found.matters) {
    const t = thingIn(note);
    const covered = !!t && tasks.some((x) => isRepairVisit(x.title) && thingIn(x.title)?.key === t.key);
    plan.push(`موضوع مفتوح في البيت: ${note}${covered || /ميعاد الفني/.test(note) ? "" : " — لسه مالوش ميعاد في خطة اليوم"}`);
  }

  const held = i.money.committed > 0 ? ` بعد حجز ${num(i.money.committed)} للالتزامات` : "";
  const own = recorded === undefined ? "" : ` زي ما قلت${recorded === null ? "" : ` (المتسجّل عندي ${num(recorded)}${held})`}`;
  if (left !== null && left < 0) {
    const r = rescuePlan(available!, spend);
    after.push(
      `الفلوس: المتاح ${num(available!)}${cur}${own} والضروري ${num(spent)} (${list(spend)})، يعني ناقص ${num(-left)}${until}. ` +
        `يتغطّى الأول: ${list(r.payNow, false) || "ولا حاجة"}. محتاج قرارك: ${list(r.uncovered, false)}.`,
    );
    why.push("الدوا والصحة بيتغطّوا قبل أي مصروف تاني");
  } else if (left !== null && (spent > 0 || found.needs.length || recorded !== undefined)) {
    const unknown = missing.some((m) => /^(سعر|تكلفة)/.test(m)) ? "، من غير اللي سعره ناقصني" : "";
    after.push(`الفلوس: المتاح ${num(available!)}${cur}${own || held}${spent ? `، والخطة ${num(spent)} (${list(spend)})، ويفضل ${num(left)}` : ""}${until}${unknown}.`);
  } else if (spent > 0) after.push(`الفلوس: الخطة ${num(spent)}${cur} (${list(spend)}).`);

  if (waits && left !== null && left >= 0) why.push(`تأجيل ${q(waits.taskTitle)} لأن اليوم بيه كله يعدّي المتاح بـ${num(asked - available!)}، والضروري متغطّي`);
  if (i.rides.length) why.push(`العربية ${i.car} و${outside.length ? "مش " : ""}متاحة وقتها`);
  if (trip) why.push(`السواق محجوز في نفس الوقت${fixed ? `، و${q(fixed.title)} ميعاده ثابت` : ""}`);
  if (errand?.who) {
    const name = errand.who.userId === i.me ? "إنت" : errand.who.alias ?? "الفرد ده";
    why.push(errand.after ? `${name} بره البيت أصلاً، فمفيش مشوار لوحده` : `${clock(errand.startMin)} أول ساعة ${name} فاضي فيها`);
    if (errand.fairReason) why.push(errand.fairReason);
  }
  if (why.length) after.push(`السبب: ${why.join("؛ ")}.`);

  const ride = fare +
    (found.ride === null || left === null ? "" : found.ride <= left ? `، ويفضل ${num(left - found.ride)}` : ` بس مش هتكفي: الفاضل ${num(left)}`);
  const back = outside.length ? `توصيل ${outside[0].task.subjectName} بالعربية لو رجعت البيت قبل ${clock(outside[0].task.startMin)}` : "";
  const option = left !== null && left < 0
    ? `${rescuePlan(available!, spend).uncovered.map((o) => o.name === CLOSED ? o.name : q(o.name)).join(" و")} بعد القبض لو الحالة تستحمل، أو ${num(-left)}${cur} من بره الميزانية`
    : waits && left !== null
    ? `${q(waits.taskTitle)} في ميعاده لو ماعدّاش ${num(left)}${cur}، أو بعد القبض`
    : trip
    ? trip.action === "delegate_transport" ? `تأجيل ${q(trip.taskTitle)} ليوم تاني من غير توصيلة` : `${q(trip.taskTitle)} في ميعاده بتوصيلة خارجية${ride}`
    : back
    ? ""
    : errand?.other
    ? `${names} ${on(errand.other.who)} الساعة ${clock(errand.other.startMin)}`
    : errand?.who
    ? `${names} توصيل للبيت`
    : "";
  if (back || option) after.push(`اختيار تاني: ${[back, option].filter(Boolean).join("، أو ")}.`);
  if (missing.length) after.push(`ناقصني أعرف: ${[...new Set(missing)].join("، ")}.`);
  return {
    clash: available !== null && asked > available ? [`إجمالي التكلفة (${num(asked)}${cur}) أعلى من المتاح ${recorded === undefined ? "في الميزانية" : "اللي قلته"} (${num(available)}${cur}).`] : [],
    plan, after,
  };
}

/** What the plan took from the customer's words: what no record has, then what a record had already. */
export function saidLines(i: {
  added: readonly FamilyOrTask[]; costs: readonly FamilyOrTask[]; met: readonly FamilyOrTask[]; needs: readonly DayNeed[]; money: Money;
  /** Taken time and who has the car, already in words. */
  others: readonly string[];
}): string[] {
  const at = (t: FamilyOrTask) => `${q(t.title)}${t.subjectName ? ` (${t.subjectName})` : ""} الساعة ${clock(t.startMin)}`;
  const items = [
    ...i.added.map((t) => at(t) + (t.estimatedCost ? ` بـ${num(t.estimatedCost)}` : "")),
    ...i.costs.map((t) => `تكلفة ${q(t.title)} ${num(t.estimatedCost ?? 0)}`),
    ...i.needs.flatMap((n) => {
      const price = n.priceSaid && n.price !== null ? num(n.price) : "";
      return n.said ? [q(n.name) + (n.forPerson ? ` (${n.forPerson})` : "") + (price && ` بـ${price}`)] : price ? [`سعر ${q(n.name)} ${price}`] : [];
    }),
    ...(i.money.recorded === undefined ? [] : [`المتاح ${num(i.money.available ?? 0)}${i.money.currency ? ` ${i.money.currency}` : ""}`]),
    ...i.others,
  ];
  return [
    ...(i.met.length ? [`متسجّل أصلاً ومحسوب مرة واحدة: ${i.met.map(at).join("، ")}.`] : []),
    ...(items.length ? [`محسوب من كلامك ومش متسجّل عندي: ${items.join("، ")}. العرض ده مابيسجّلش حاجة: اللي في «نصيب العميل» بيتسجّل لو وافق، والباقي اعرض عليه تسجّله.`] : []),
  ];
}
