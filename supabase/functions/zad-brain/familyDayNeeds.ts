// What a family day needs beyond its appointments: medicine and home stock that end by then, the money until payday, and
// who brings them. It only joins engines that exist (medicineRunOut, zad_pantry_runout_for, paidBefore, rescuePlan,
// freeAdult, the day solver's plan). A number is a stored row or a sum of stored rows; what is not stored is named.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { isMinorMeshMember, type MeshMember, type ProtectedLifeBlock, resolveMemberLifeProfile } from "../_shared/familyAgentMesh.ts";
import type { FamilyOrTask, PriorityTier, TaskAssignment } from "../_shared/familyOrOptimizer.ts";
import { loadFamilyScope } from "../_shared/familyScope.ts";
import { freeAdult, type Slot } from "../_shared/freeAdult.ts";
import { clock } from "../_shared/or/familyDayText.ts";
import { medicineRunOut, type RunOutRow } from "../_shared/or/medicineRunOut.ts";
import { runoutOf, type RunoutRow } from "../_shared/pantryRunout.ts";
import { type Outflow, type OutflowKind, rescuePlan } from "./crisisPriority.ts";
import { isSurprise } from "./execFamilyRelay.ts";
import { loadPaidRows, paidBefore } from "./ownPurchasePrice.ts";

export type Home = { sender: MeshMember; members: MeshMember[] };
export type Times = ReadonlyMap<string, readonly ProtectedLifeBlock[]>;

export interface DayNeed {
  kind: "medicine" | "grocery";
  name: string;
  forPerson: string | null;
  /** What the family paid for one last time; null when no bill has it. */
  price: number | null;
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
}

export interface Money { available: number | null; daysLeft: number | null; committed: number; currency: string }

const MAX_STOCK = 3, DAY_MS = 86_400_000;
const RIDE = /[أا]وبر|uber|careem|تاكسي|taxi|indrive|ديدي|didi/i;
const q = (s: string) => `«${s}»`;
const num = (n: number) => String(Math.round(n * 100) / 100);
const sum = (xs: readonly number[]) => xs.reduce((a, b) => a + b, 0);
const daysText = (n: number) => n === 1 ? "يوم واحد" : n === 2 ? "يومين" : `${n} ${n <= 10 ? "أيام" : "يوم"}`;

type MedRow = RunOutRow & {
  id: string; user_id: string; name: string; for_person: string | null; dose_times: string | null; is_private: boolean | null;
  category: string | null; is_recurring: boolean | null;
};
type Chore = { source_ref: string; assigned_to: string | null; is_completed: boolean; completed_at: string | null; response_status: string | null };
type Paid = { title: string | null; merchant_name: string | null; amount: number; currency: string | null };

export async function loadDayNeeds(sb: SupabaseClient, i: {
  userId: string; familyId: string; day: string; today: string; home: Home | null; currency: string; hasDriver: boolean;
}): Promise<DayNeeds> {
  const { userId, familyId, day, today, home, currency } = i;
  const found: DayNeeds = { needs: [], more: 0, missing: [], ride: null };
  if (day < today) return found;
  const others = (home?.members ?? []).filter((m) => m.userId !== userId);
  const [scope, meds, stock, paid, rides] = await Promise.all([
    loadFamilyScope(sb, userId, familyId),
    sb.from("zad_pharmacy_items").select("id,user_id,name,for_person,dose_times,remaining_quantity,daily_dose_count,units_per_dose,is_private,category,is_recurring")
      .in("user_id", [userId, ...others.map((m) => m.userId)]).limit(200),
    sb.rpc("zad_pantry_runout_for", { p_user: userId }),
    loadPaidRows(sb, userId),
    i.hasDriver
      ? sb.from("zad_transactions").select("title,merchant_name,amount,currency").eq("user_id", userId).eq("is_expense", true)
        .gte("created_at", new Date(Date.now() - 90 * DAY_MS).toISOString()).order("created_at", { ascending: false }).limit(300)
      : { data: [], error: null },
  ]);
  if (meds.error) found.missing.push("أدوية البيت");
  if (stock.error) found.missing.push("مخزن البيت");
  const price = (name: string) => paidBefore(paid, name, 0, currency)?.price ?? null;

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
      price: price(m.name), ownerId: m.user_id, hidden, endsOn: out.runOutDate, firstMissing: doses[covered] ?? null, inCharge: null,
    });
  }
  found.missing.push(...noCount.slice(0, 3));

  // The refill chain (medicineTask.ts) may already have asked somebody, or the medicine came in the last three days.
  const tasks = due.length
    ? await sb.from("family_chores").select("source_ref,assigned_to,is_completed,completed_at,response_status").eq("family_id", familyId)
      .eq("source_kind", "medicine_refill").in("source_ref", due.map((n) => n.id))
    : { data: [], error: null };
  // Not knowing is said, so a second task is never sent in silence.
  if (tasks.error) found.missing.push("مهام الدوا المفتوحة عند حد تاني");
  const chores = (tasks.data ?? []) as Chore[];
  for (const { id, ...need } of due) {
    const mine = chores.filter((c) => c.source_ref === id);
    if (mine.some((c) => c.is_completed && Date.parse(c.completed_at ?? "") > Date.now() - 3 * DAY_MS)) continue;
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
      kind: "grocery", name: r.item_name, forPerson: null, price: price(r.item_name), ownerId: null, hidden: false, endsOn, firstMissing: null,
      inCharge: null, left: out.daysLeft,
    });
  }
  const items = [...ends.values()].sort((a, b) => a.left - b.left || a.name.localeCompare(b.name));
  found.needs.push(...items.slice(0, MAX_STOCK).map(({ left: _left, ...n }) => n));
  found.more = Math.max(0, items.length - MAX_STOCK);

  const ride = ((rides.data ?? []) as Paid[]).find((t) =>
    RIDE.test(`${t.title ?? ""} ${t.merchant_name ?? ""}`) && Number(t.amount) > 0 && (!t.currency || t.currency === currency)
  );
  found.ride = ride ? Number(ride.amount) : null;
  return found;
}

/** What the solver may spend on appointments: what the needs leave, and never less than the ones that cannot wait. */
export function headroom(available: number, needs: readonly DayNeed[], tasks: readonly FamilyOrTask[]): number {
  const must = sum(tasks.filter((t) => t.priorityTier !== "routine_outing").map((t) => t.estimatedCost ?? 0));
  return Math.max(available - sum(needs.map((n) => n.price ?? 0)), must);
}

/** Every minute an adult is taken: their own rest and doses, their appointments, and the ones they take a child to. */
export function busySlots(ids: readonly string[], tasks: readonly FamilyOrTask[], times: Times): Record<string, Slot[]> {
  return Object.fromEntries(ids.map((id) => [id, [
    ...(times.get(id) ?? []), ...tasks.filter((t) => t.ownerUserId === id || t.participantUserIds?.includes(id)),
  ].map(({ startMin, endMin }) => ({ startMin, endMin }))]));
}

interface Person { userId: string; alias: string | null; minor: boolean; elder: boolean }
const people = (home: Home | null, me: string): Person[] =>
  !home ? [{ userId: me, alias: null, minor: false, elder: false }] : [home.sender, ...home.members.filter((m) => m.userId !== home.sender.userId)]
    .map((m) => ({
      userId: m.userId, alias: m.alias ?? m.label ?? null, minor: isMinorMeshMember(m), elder: resolveMemberLifeProfile(m).ageGroup === "elder",
    }));

export interface Errand {
  needs: DayNeed[];
  /** null: no adult is free that day. */
  who: Person | null;
  /** The outing it joins, or its own hour. */
  after: FamilyOrTask | null;
  startMin: number;
  /** Another adult who could go, for the other option. */
  other: { who: Person; startMin: number } | null;
}

const OPEN = 10 * 60, CLOSE = 21 * 60, ERRAND_MIN = 45;

/** One errand for everything: an adult already out, else the first hour an adult is free. An elder only when no one else can. */
export function planErrand(i: {
  needs: readonly DayNeed[]; tasks: readonly FamilyOrTask[]; assignments: readonly TaskAssignment[]; me: string; home: Home | null; times: Times;
  refused: ReadonlySet<string>; nowMin: number;
}): Errand | null {
  const needs = i.needs.filter((n) => !n.inCharge);
  if (!needs.length) return null;
  // Nobody can be asked without a name.
  const all = people(i.home, i.me), adults = all.filter((p) => !p.minor && !i.refused.has(p.userId) && (p.alias || p.userId === i.me));
  const kids = new Set(all.filter((p) => p.minor).map((p) => p.userId));
  const kept = i.tasks.flatMap((t) => {
    const a = i.assignments.find((x) => x.taskId === t.id);
    return !a || a.action === "defer" ? [] : [{ ...t, startMin: a.assignedStartMin, endMin: a.assignedEndMin }];
  });
  // Work is not an outing to add to, a surprise must not show in anybody's part, and the shops must be open on the way back.
  const open = (m: number) => m > i.nowMin && m >= OPEN - 60 && m <= CLOSE;
  const out = kept.filter((t) => t.id.startsWith("appt:") && t.priorityTier !== "work_commitment" && !isSurprise(t.title) && open(t.endMin))
    .sort((a, b) => a.startMin - b.startMin).flatMap((t) => {
      const kid = kids.has(t.participantUserIds?.[0] ?? "");
      const id = kid ? i.me : t.participantUserIds ? t.participantUserIds[0] : t.subjectName ? "" : i.me;
      const who = adults.find((p) => p.userId === id);
      const elsewhere = kid && kept.some((o) => o !== t && o.ownerUserId === i.me && o.startMin < t.endMin && t.startMin < o.endMin);
      return who && !elsewhere ? [{ who, after: t, startMin: t.endMin }] : [];
    });
  const awake = new Map([...i.times].map(([id, b]) => [id, b.filter((x) => x.reason !== "meds")] as const));
  const busy = busySlots(adults.map((p) => p.userId), kept, awake);
  const trip = (from: readonly Person[]) => {
    for (let m = Math.max(OPEN, Math.ceil(i.nowMin / 60) * 60); m + ERRAND_MIN <= CLOSE; m += 60) {
      const free = freeAdult({ startMin: m, endMin: m + ERRAND_MIN }, "", from, busy);
      if (free) return { who: from.find((p) => p.userId === free.userId)!, after: null, startMin: m };
    }
    return null;
  };
  const pick = (from: readonly Person[]) => out.find((o) => from.includes(o.who)) ?? trip(from);
  const best = pick(adults.filter((p) => !p.elder)) ?? pick(adults);
  return { needs, who: null, after: null, startMin: 0, ...best, other: trip(adults.filter((p) => !p.elder && p !== best?.who)) };
}

/** The errand as the one who goes may read it: a medicine closed to them is only «حاجة للبيت». */
export async function errandPart(sb: SupabaseClient, familyId: string, e: Errand & { who: Person }): Promise<string> {
  const scope = await loadFamilyScope(sb, e.who.userId, familyId).catch(() => null);
  const names = e.needs.map((n) => n.ownerId === null || scope?.can(n.ownerId, "medicines", { medicinePrivate: n.hidden }) ? q(n.name) : "حاجة للبيت");
  return `مشوار ${e.after ? "في السكة" : `الساعة ${clock(e.startMin)}`}: ${[...new Set(names)].join("، ")}`;
}

const KIND: Readonly<Record<PriorityTier, OutflowKind>> = {
  emergency_health: "medicine", fixed_critical: "medicine", work_commitment: "transport", routine_outing: "other",
};

/** What the caller reads beside the solver's plan: the money clash, the errand, the money before and after, why, the other option, what is missing. */
export function dayLines(i: {
  day: string; me: string; money: Money; found: DayNeeds; errand: Errand | null; tasks: readonly FamilyOrTask[]; assignments: readonly TaskAssignment[];
}): { clash: string[]; plan: string[]; after: string[] } {
  const { found, errand, tasks, assignments } = i, { available, currency } = i.money;
  const cur = currency ? ` ${currency}` : "", task = (a: TaskAssignment) => tasks.find((t) => t.id === a.taskId);
  const bought: Outflow[] = found.needs.flatMap((n) => n.price === null ? [] : [{ name: n.name, amount: n.price, kind: n.kind }]);
  const spend = [...bought, ...assignments.filter((a) => a.totalCost > 0).map((a) => ({ name: a.taskTitle, amount: a.totalCost, kind: KIND[a.priorityTier] }))];
  const spent = sum(spend.map((o) => o.amount)), asked = sum([...bought.map((o) => o.amount), ...tasks.map((t) => t.estimatedCost ?? 0)]);
  const left = available === null ? null : available - spent;
  const list = (xs: readonly Outflow[]) => xs.map((o) => `${o.name} ${num(o.amount)}${bought.includes(o) ? " بآخر سعر" : ""}`).join(" + ");
  const until = i.money.daysLeft === null ? "" : ` لحد القبض (${daysText(i.money.daysLeft)})`;

  const waits = assignments.find((a) => a.action === "defer" && (task(a)?.estimatedCost ?? 0) > 0 && !task(a)?.needsDriver);
  const trip = assignments.find((a) => a.action !== "keep" && task(a)?.needsDriver);
  const fixed = trip && tasks.find((t) => t.needsDriver && !t.reschedulable && t.id !== trip.taskId);
  const missing = [
    ...found.needs.filter((n) => n.price === null).map((n) => `سعر ${q(n.name)}`), ...found.missing,
    ...(trip && found.ride === null ? ["سعر التوصيلة الخارجية"] : []),
    ...(available === null && (asked > 0 || found.needs.length) ? ["ميزانية الشهر"] : []),
  ];

  const on = (p: Person) => p.userId === i.me ? "عليك إنت" : `على ${p.alias ?? "فرد من البيت"}`;
  const plan: string[] = [], why: string[] = [], after: string[] = [];
  const names = (errand?.needs ?? []).map((n) => q(n.name) + (n.forPerson ? ` (${n.forPerson})` : "")).join(" و");
  if (errand) {
    const early = errand.who && errand.needs.some((n) => n.kind === "medicine" && (n.endsOn < i.day || (n.firstMissing ?? 1440) < errand.startMin));
    const when = errand.after ? `في السكة بعد ${q(errand.after.title)} (${clock(errand.startMin)})` : `الساعة ${clock(errand.startMin)}`;
    plan.push(
      (errand.who ? `${names}: مشوار واحد ${on(errand.who)} ${when}` : `${names}: محدش فاضي له في اليوم ده، اطلبوه توصيل للبيت`) +
        (early ? "، ورصيد الدوا بيخلص قبلها فالأحسن يتجاب بدري عن كده" : "") + (found.more ? `، وفي البيت ${num(found.more)} حاجات تانية قربت تخلص` : ""),
    );
  }
  for (const n of found.needs) if (n.inCharge) plan.push(`${q(n.name)}: مهمته مفتوحة أصلاً عند ${n.inCharge}، فمش هتتبعت تاني`);

  if (left !== null && left < 0) {
    const r = rescuePlan(available!, spend);
    after.push(
      `الفلوس: المتاح ${num(available!)}${cur} والضروري ${num(spent)} (${list(spend)})، يعني ناقص ${num(-left)}${until}. ` +
        `يتغطّى الأول: ${list(r.payNow) || "ولا حاجة"}. محتاج قرارك: ${list(r.uncovered)}.`,
    );
    why.push("الدوا والصحة بيتغطّوا قبل أي مصروف تاني");
  } else if (left !== null && (spent > 0 || found.needs.length)) {
    const held = i.money.committed > 0 ? ` بعد حجز ${num(i.money.committed)} للالتزامات` : "";
    const unknown = missing.some((m) => /^(سعر|تكلفة)/.test(m)) ? "، من غير اللي سعره ناقصني" : "";
    after.push(`الفلوس: المتاح ${num(available!)}${cur}${held}${spent ? `، والخطة ${num(spent)} (${list(spend)})، ويفضل ${num(left)}` : ""}${until}${unknown}.`);
  } else if (spent > 0) after.push(`الفلوس: الخطة ${num(spent)}${cur} (${list(spend)}).`);

  if (waits && left !== null && left >= 0) why.push(`تأجيل ${q(waits.taskTitle)} لأن اليوم بيه كله يعدّي المتاح بـ${num(asked - available!)}، والضروري متغطّي`);
  if (trip) why.push(`السواق محجوز في نفس الوقت${fixed ? `، و${q(fixed.title)} ميعاده ثابت` : ""}`);
  if (errand?.who) {
    const name = errand.who.userId === i.me ? "إنت" : errand.who.alias ?? "الفرد ده";
    why.push(errand.after ? `${name} بره البيت أصلاً، فمفيش مشوار لوحده` : `${clock(errand.startMin)} أول ساعة فيها حد فاضي`);
  }
  if (why.length) after.push(`السبب: ${why.join("؛ ")}.`);

  const ride = found.ride === null
    ? " (سعرها مش متسجّل عندي)"
    : ` (آخر مرة ${num(found.ride)}${cur})` + (left === null ? "" : found.ride <= left ? `، ويفضل ${num(left - found.ride)}` : ` بس مش هتكفي: الفاضل ${num(left)}`);
  const option = left !== null && left < 0
    ? `${rescuePlan(available!, spend).uncovered.map((o) => q(o.name)).join(" و")} بعد القبض لو الحالة تستحمل، أو ${num(-left)}${cur} من بره الميزانية`
    : waits && left !== null
    ? `${q(waits.taskTitle)} في ميعاده لو ماعدّاش ${num(left)}${cur}، أو بعد القبض`
    : trip
    ? trip.action === "delegate_transport" ? `تأجيل ${q(trip.taskTitle)} ليوم تاني من غير توصيلة` : `${q(trip.taskTitle)} في ميعاده بتوصيلة خارجية${ride}`
    : errand?.other
    ? `${names} ${on(errand.other.who)} الساعة ${clock(errand.other.startMin)}`
    : errand?.who
    ? `${names} توصيل للبيت`
    : "";
  if (option) after.push(`اختيار تاني: ${option}.`);
  if (missing.length) after.push(`ناقصني أعرف: ${[...new Set(missing)].join("، ")}.`);
  return {
    clash: available !== null && asked > available ? [`إجمالي التكلفة (${num(asked)}${cur}) أعلى من المتاح في الميزانية (${num(available)}${cur}).`] : [],
    plan, after,
  };
}
