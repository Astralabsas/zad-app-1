// 8.2: «رتّبلي يوم العيلة»: مواعيد العميل ومشاوير سواق البيت في يوم، والتعارض بينهم، واقتراح ترتيب. قراءة بس.
// المواعيد مالهاش مشاركة بين الأفراد، فبنقرا مواعيد المنادي لوحده وعمرنا ما نكشف ميعاد حد تاني.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { buildMemberAgentHandoff, familyMeshEnabled, isMinorMeshMember, type MeshMember, type ProtectedLifeBlock, resolveMemberLifeProfile } from "../_shared/familyAgentMesh.ts";
import { needsTwoOk, twoOkAbove, twoOkNote } from "../_shared/houseRules.ts";
import { type FamilyOrPlan, type FamilyOrProblem, type FamilyOrTask, outsideRidePenalty, type TaskAssignment } from "../_shared/familyOrOptimizer.ts";
import { freeAdult } from "../_shared/freeAdult.ts";
import { loadFamilyScope } from "../_shared/familyScope.ts";
import { resolveKin } from "../_shared/kinship.ts";
import { isMinorAccount } from "../_shared/minor.ts";
import { buildFamilyDay, type DayAppt, type DayDriver, type DayTrip } from "../_shared/or/familyDay.ts";
import { clock, familyDayText } from "../_shared/or/familyDayText.ts";
import { civilDateIn } from "../_shared/or/medicineTask.ts";
import { tzOffsetMin } from "../_shared/or/travelCompanion.ts";
import type { AgreedTask } from "./dayChange.ts";
import { isSurprise, RELAY_TEXT_MAX } from "./execFamilyRelay.ts";
import { type HandoffPort, supabaseHandoffPort } from "./execMemberHandoff.ts";
import {
  busySlots, dayLines, type DayNeeds, errandPart, headroom, type Home, loadDayNeeds, type Money, planErrand, planRides, type Ride, ridePart, saidBusy,
  saidLines,
} from "./familyDayNeeds.ts";
import { busyFromAskReply } from "./familyDayContext.ts";
import { loadWeeklyLoad, NO_LOAD, sortByFairness, type WeeklyLoad } from "./familyDayFairness.ts";
import { freeFirst, loadOutcomes, NO_OUTCOMES, type Outcomes, type Topic } from "./familyDayOutcome.ts";
import { medical } from "./familyWork.ts";
import { buildRankedOptions, type RankedOption, rankedOptionsLines } from "./familyDayAlternatives.ts";
import { externalFixedQuestions, isClinicFixed, isExternallyFixed, isParentsMeeting, personImpactLines } from "./familyDayImpact.ts";
import { type Act, ownSteps, runOwnSteps } from "./familyDayMine.ts";
import { isVirtual, withPeople } from "./familyDayPeople.ts";
import { isMedical, minutes, readSaid, type Said, saidRows, unsaidNumbers } from "./familyDaySaid.ts";
import { isExplicitApproval } from "./memberGoalWiring.ts";
import type { RunContext } from "./validators.ts";
import { solveFamilyScheduleConflictsMilp } from "../_shared/or/familyMilp.ts";

export const FAMILY_DAY_INTENT =
  /(رتب|نظم|ظبط)\S*.{0,20}(يوم|بكره|النهارده|مشاوير|مواعيد)|(تعارض|متعارض|يتعارض|بيخبط|تخبط).{0,30}(مواعيد|مشاوير|مشوار|ميعاد|سواق)|(مواعيد|مشاوير|مشوار|ميعاد).{0,30}(تعارض|متعارض|يتعارض|بيخبط|تخبط)/;

// One day that mixes areas (when, the car, the medicine, the money) with somebody of the family is this plan, not one
// area's tool. Same normalised text as above; \b never matches Arabic, so a word ends at a space or a mark.
const word = (w: string) => new RegExp(`(?:^|[\\s،,.])(?:و|ف)?(?:ال|لل|ل|ب)?(?:${w})(?=$|[\\s،,.؟?!])`);
const SOMEONE = word("ابني|بنتي|ولدي|عيال|عيالي|ولاد|ولادي|مراتي|زوجتي|جوزي|زوجي|ماما|امي|والدتي|بابا|ابويا|ابوي|والدي|تيتا|جدتي|جدو|جدي|اختي|اخويا|اخوي");
const AREAS: readonly RegExp[] = [
  word("دكتور|دكتوره|ميعاد|معاد|موعد|مواعيد|كشف|عياده|مستشفي|اجتماع|تمرين|مشغول|مشغوله|(?:في|عندي|عنده|عندها) (?:ال)?(?:شغل|دوام)|ساعه (?:[0-9٠-٩]+|واحده|اتنين|تلاته|ثلاث|اربعه?|خمسه?|سته?|سبعه?|تمانيه|ثمان|تسعه?|عشره?|حداشر|اتناشر)"),
  word("عربيه|عربيتي|سياره|سيارتي|سواق|سايق|توصيله"),
  word("دوا|دواء|دواها|دواه|ادويه|علاج|علاجها|علاجه|انسولين"),
  /(?:معايا|معاي|معي|فاضلي?|(?:عندي|معايا|معي) (?:الا|غير))\s+(?:بس\s+)?[0-9٠-٩]{2,}|(?:لحد|قبل|لين|لغايه|علي|و)\s?(?:ال)?(?:قبض|راتب|مرتب|معاش)|فلوس\S*\s+(?:\S+\s+)?(?:خلصت|تخلص|قليله|مش هتكفي)/,
];
/** An order for one thing («فكرني…», «سجل…», «ابعت ل…») keeps its own tool, whatever it mentions. */
const ONE_ORDER = /^\s*(?:يا\s+)?(?:زادو?\s+)?(?:لو سمحت\s+|ممكن\s+)?(?:فكرني|فكريني|ذكرني|ذكريني|نبهني|نبهيني|صحيني|سجل|سجلي|ضيف|ضيفي|اضف|زود|حط|قول|قولي|ابعت|ابعتي|ارسل|كلم|وصل|اطلب|شيل|امسح|احذف|الغي|صرفت|دفعت|اشتريت)\s/;

/** Somebody is hurt or ill now: the answer is words and an ambulance, never a plan. */
const URGENT = word("بلع|بلعت|اسعاف|طوار[ئي]|حادثه?|وقع|وقعت|مغمي|اغمي|نزيف|بينزف|بتنزف|تسمم|اختناق|بيختنق|بتختنق|تشنجات?|سخنه?|سخونيه|سخونه|حرارته|حرارتها|الحقني|الحقوني|اتحجزت? في المستشفي");
const areas = (norm: string) => AREAS.filter((a) => a.test(norm)).length;

export const mixesFamilyDay = (norm: string): boolean =>
  !ONE_ORDER.test(norm) && !URGENT.test(norm) && SOMEONE.test(norm) && areas(norm) >= 2;

/** The customer asks what to do or who goes, or two things meet. */
const ASKS_PLAN = /(?:ا|ن|ه|هن)عمل\s+(?:اي|ايه)(?=$|[\s،,.؟?!])|(?:ا|ن|هن)تصرف|(?:وش|ايش|شو)\s+(?:ا|ن)سوي|(?:مين|من)\s+(?:ه?ي|راح ي)(?:جيب|روح|اخد|وصل|ودي)|نلحق|هلحق|(?:ا|ن)وفق بين|نفس (?:ال)?(?:معاد|ميعاد|موعد|وقت|ساعه)/;

/** A day to plan for sure. Two areas alone may as well be a dose taken or a letter to school: the tool is offered then, not forced. */
export const asksFamilyDay = (norm: string): boolean =>
  FAMILY_DAY_INTENT.test(norm) || (mixesFamilyDay(norm) && (areas(norm) >= 3 || ASKS_PLAN.test(norm)));

/** كل فرد بالغ تاني ليه ميعاد في الخطة: سطر لكل ميعاد بتاعه هو بس (for_person)، ومفيش حاجة عن فرد تاني. */
export interface MemberPart { userId: string; alias: string; lines: string[] }

const plain = (s: string) =>
  s.replace(/[\u064B-\u065F\u0670]/g, "").replace(/[أإآ]/g, "ا").replace(/ى/g, "ي").replace(/ة/g, "ه").trim().toLowerCase().replace(/^ال/, "");

const LINE_BY_ACTION: Record<string, (t: string, at: string) => string> = {
  keep: (t, at) => `«${t}» الساعة ${at}`,
  shift: (t, at) => `«${t}» اتقترح ينتقل لـ${at}`,
  delegate_transport: (t, at) => `«${t}» الساعة ${at} بتوصيلة خارجية`,
  defer: (t) => `«${t}» اتقترح يتأجل ليوم تاني`,
};

/** الفرد الوحيد (غير المنادي) اللي اسمه المستعار يطابق الاسم: صفر أو اتنين = null. */
export function uniqueMember(name: string | null | undefined, home: { sender: MeshMember; members: MeshMember[] }): MeshMember | null {
  const who = plain(name ?? "");
  if (!who) return null;
  const hit = home.members.filter((m) => m.userId !== home.sender.userId && plain(String(m.alias ?? "")) === who);
  return hit.length === 1 ? hit[0] : null;
}

/** The member a said name means: by name, or by the word for them («مراتي»). Not exactly one = null, so nobody is asked. */
function saidMember(name: string, userId: string, home: Home | null): { userId: string; alias: string | null } | null {
  if (/^(me|[أا]نا)$/i.test(name) || (home && plain(name) === plain(home.sender.alias ?? ""))) return { userId, alias: null };
  if (!home) return null;
  const others = home.members.filter((m) => m.userId !== userId).map((m) => ({ ...m, name: m.alias ?? "", householdRole: m.householdRole ?? m.role }));
  const kin = resolveKin(name, others, home.sender.householdRole ?? home.sender.role);
  return uniqueMember(name, home) ?? (kin.kind === "ok" ? kin.candidate : null);
}

export function memberParts(day: string, assignments: readonly TaskAssignment[], home: { sender: MeshMember; members: MeshMember[] },
  refused: ReadonlySet<string> = new Set(), errands: ReadonlyArray<{ userId: string; line: string }> = [], mine: readonly string[] = [],
) {
  const adults = new Map<string, MemberPart>(), minors: string[] = [];
  for (const a of assignments) {
    if (!a.taskId.startsWith("appt:")) continue;
    const m = uniqueMember(a.subjectName, home);
    if (!m || refused.has(m.userId)) continue;
    const name = m.alias ?? a.subjectName;
    if (isMinorMeshMember(m)) { if (!minors.includes(name)) minors.push(name); continue; }
    if (isSurprise(a.taskTitle)) continue;
    const part = adults.get(m.userId) ?? { userId: m.userId, alias: name, lines: [] };
    part.lines.push((LINE_BY_ACTION[a.action] ?? LINE_BY_ACTION.keep)(a.taskTitle, clock(a.assignedStartMin)));
    adults.set(m.userId, part);
  }
  // An errand or a ride is a line of that adult's own part, so the same accept and refuse carry it.
  for (const errand of errands) {
    const goes = home.members.find((m) => m.userId === errand.userId && m.userId !== home.sender.userId);
    if (!goes) continue;
    const part = adults.get(goes.userId) ?? { userId: goes.userId, alias: goes.alias ?? "", lines: [] };
    adults.set(goes.userId, { ...part, lines: [...part.lines, errand.line] });
  }
  const parts = [...adults.values()].sort((x, y) => x.userId < y.userId ? -1 : 1);
  // مفتاح الخطة: يتغيّر لو أي جزء اتغيّر، فالموافقة بتاعة خطة معيّنة مش أي خطة.
  let h = 2166136261;
  for (const c of `${day}|${parts.map((p) => `${p.userId}:${p.lines.join("/")}`).join("|")}${mine.map((m) => `|me:${m}`).join("")}`) h = Math.imul(h ^ c.charCodeAt(0), 16777619) >>> 0;
  return { parts, minors, key: h.toString(36) };
}

/** A part already sent for a day: the newest first. */
export interface SentPart { to: string; status: string; message: string }

export interface DayHandoffPort extends HandoffPort {
  /** null when the read failed, so nothing is sent blind. */
  dayParts(fromUser: string, day: string): Promise<SentPart[] | null>;
}

export function supabaseDayPort(sb: SupabaseClient): DayHandoffPort {
  return {
    ...supabaseHandoffPort(sb),
    async dayParts(fromUser, day) {
      const { data, error } = await sb.from("zad_agent_handoffs").select("to_user_id,status,payload").eq("from_user_id", fromUser)
        .eq("handoff_kind", "errand").eq("payload->>day", day).order("created_at", { ascending: false }).limit(50);
      if (error) return null;
      return ((data ?? []) as Array<{ to_user_id: string; status: string; payload: { message?: string } }>)
        .map((r) => ({ to: r.to_user_id, status: r.status, message: String(r.payload?.message ?? "") }));
    },
  };
}

/** Unknown stays null: a cost only counts when the option said it knew it. */
const knownCost = (o: RankedOption) => (o.costText === "مش معروفة" ? null : o.cost);

/** The agreed plan as one decision row: what was shown, what was chosen, and why. The errands are what the user asked
 *  for, so a failed write is logged and never stops the apply. */
export async function logPlanDecision(
  sb: SupabaseClient, userId: string, day: string, planKey: string,
  options: readonly RankedOption[], partsByOption: readonly (readonly MemberPart[])[], optNum: number,
): Promise<void> {
  try {
    const chosen = options[optNum - 1];
    const cost = knownCost(chosen);
    const { error } = await sb.from("zad_decision_log").insert({
      user_id: userId, label: `خطة يوم ${day}`, kind: "day_plan", ...(cost !== null && { one_time_cost: cost }),
      outcome: {
        plan_key: planKey,
        options: options.map((o, i) => ({
          label: o.summary, cost: knownCost(o), cost_text: o.costText, time_span: o.timeSpan, risk: o.risk,
          per_member: partsByOption[i].map((p) => ({ alias: p.alias, lines: p.lines })),
        })),
        chosen: optNum,
        reason: `رقم ${chosen.rank} من ${options.length}${chosen.recommended ? " (الأرشح)" : " (العميل اختارها)"}: التكلفة ${chosen.costText} · المخاطرة ${chosen.risk}`,
      },
    });
    if (error) console.warn("[family-day] plan decision not saved:", error.message);
  } catch (e) {
    console.warn("[family-day] plan decision not saved:", e instanceof Error ? e.message : e);
  }
}

const partMessage = (day: string, p: MemberPart) => `خطة يوم ${day}:\n- ${p.lines.join("\n- ")}`.slice(0, RELAY_TEXT_MAX);

/** The newest part this person got for the day is this same text and still stands: don't ask again. */
const unchanged = (day: string, p: MemberPart, asked: readonly SentPart[]) => {
  const last = asked.find((r) => r.to === p.userId);
  return !!last && last.status !== "expired" && last.message.trim() === partMessage(day, p).trim();
};

/**
 * Whoever refused their part is away that whole day: busy for every free-adult suggestion. Their own appointment
 * cannot move, so the solver's change to it is dropped and the returned note says so.
 */
function withoutRefusers(day: string, built: DayBuilt, home: Home, refused: ReadonlySet<string>) {
  const times = new Map(built.times), notes: string[] = [];
  const whose = (name: string | null | undefined) => {
    const m = uniqueMember(name, home);
    return m && refused.has(m.userId) ? m : null;
  };
  const assignments = built.assignments.map((a) => {
    const t = whose(a.subjectName) && built.problem.tasks.find((x) => x.id === a.taskId);
    return t ? { ...a, action: "keep" as const, assignedStartMin: t.startMin, assignedEndMin: t.endMin } : a;
  });
  for (const m of home.members.filter((x) => refused.has(x.userId))) {
    times.set(m.userId, [...(times.get(m.userId) ?? []), { startMin: 0, endMin: 1440, reason: "rest" }]);
    const own = assignments.filter((a) => a.taskId.startsWith("appt:") && whose(a.subjectName)?.userId === m.userId)
      .map((a) => `«${a.taskTitle}» الساعة ${clock(a.assignedStartMin)}`);
    notes.push(
      `${m.alias ?? m.label} اعتذر عن جزءه ليوم ${day}: مش متاح اليوم كله ومش هيتبعتله تاني.` +
        (own.length ? ` ميعاده هو (${own.join("، ")}) مابيتنقلش.` : ""),
    );
  }
  return { assignments, times, notes };
}

/** A child's event another adult takes, because the plan is better that way than with the caller's own hours moved. */
interface Given { named?: true; task: FamilyOrTask; who: { userId: string; alias: string }; /** The plan if they say no. */ instead: string }

type DayBuilt = {
  family: string; home: Home | null; problem: FamilyOrProblem; assignments: TaskAssignment[]; collisions: Parameters<typeof familyDayText>[0];
  times: ReadonlyMap<string, readonly ProtectedLifeBlock[]>;
  needs: DayNeeds; money: Money;
  today: string; timeZone: string; costs: ReadonlyMap<string, number | null | undefined>;
  rides: Ride[]; car: string; given: Given[];
  /** What only the customer's words have: new appointments, a cost, taken time; and what a record had already. */
  said: { added: FamilyOrTask[]; costs: FamilyOrTask[]; met: FamilyOrTask[]; others: string[] };
  /** Minutes already gone when the plan is for today, else 0. */
  nowMin: number;
  /** 7-day confirmed errand/chore load per adult. */
  load: WeeklyLoad;
  outcomes: Outcomes;
  /** Solver alternative plans for Row 7 ranking. */
  solverAlternatives: readonly FamilyOrPlan[];
  /** Caller-kept fallback when another adult took a child's event. */
  asIsFallback?: {
    tasks: readonly FamilyOrTask[];
    assignments: readonly TaskAssignment[];
    rides: readonly Ride[];
    alternatives: readonly FamilyOrPlan[];
  } | null;
  /** Recomputes car rides for any candidate plan's tasks and assignments. */
  ridesFor: (tasks: readonly FamilyOrTask[], assignments: readonly TaskAssignment[]) => Ride[];
};

const adultsOf = (home: Home) => home.members.map((m) => ({ userId: m.userId, alias: m.alias ?? m.label ?? null, minor: isMinorMeshMember(m) }));

/** The second of two things that need the caller at the same hour, or a child's event in time they said is taken: the one another adult could take. */
function needsAnother(tasks: readonly FamilyOrTask[], me: string, home: Home, times: ReadonlyMap<string, readonly ProtectedLifeBlock[]>): FamilyOrTask[] {
  const minors = new Set(home.members.filter((m) => isMinorMeshMember(m)).map((m) => m.userId));
  const isKids = (t: FamilyOrTask) => minors.has(t.participantUserIds?.[0] ?? "");
  const mine = tasks.filter((t) => t.id.startsWith("appt:") && t.participantUserIds?.length === 1 && (t.participantUserIds[0] === me || (isKids(t) && t.ownerUserId === me)))
    .sort((a, b) => a.startMin - b.startMin || (a.id < b.id ? -1 : a.id > b.id ? 1 : 0));
  const out = mine.filter((t) => isKids(t) && saidBusy(times, me, t)), seen = new Set(out.map((t) => t.id));
  for (let i = 0; i < mine.length; i++) {
    for (let j = i + 1; j < mine.length; j++) {
      // The child's event is the one another adult can take, never the caller's own beside it.
      const [a, b] = isKids(mine[i]) && !isKids(mine[j]) ? [mine[j], mine[i]] : [mine[i], mine[j]];
      if (seen.has(b.id) || !(a.startMin < b.endMin && b.startMin < a.endMin)) continue;
      seen.add(b.id);
      out.push(b);
    }
  }
  return out;
}

/**
 * م١.٥: ميعادين للمنادي في نفس الوقت ⇒ مين الكبير الفاضي ياخد التاني. الانشغال = أوقاته المحمية (اللي متاح قراها)
 * ومهامه في الخطة. اقتراح بس، ومحتاج موافقتهم؛ القاصر عمره ما يتقترح.
 */
export function freeAdultLines(
  tasks: readonly FamilyOrTask[], me: string, home: Home, times: ReadonlyMap<string, readonly ProtectedLifeBlock[]>,
  outcomes: Outcomes = NO_OUTCOMES,
): string[] {
  const adults = adultsOf(home), busy = busySlots(adults.map((a) => a.userId), tasks, times);
  return needsAnother(tasks, me, home, times).flatMap((b) => {
    if (isSurprise(b.title)) return [];
    const topic: Topic = medical(b.title) ? "medicine" : "errand";
    const who = freeFirst({ startMin: b.startMin, endMin: b.endMin }, me, sortByFairness(adults, NO_LOAD, outcomes, topic), busy, outcomes, topic);
    return who?.alias ? [`«${b.title}» ممكن يروحه ${who.alias} (مفيش حاجة متسجّلة وقتها) — اقتراح بس، محتاج موافقتهم.`] : [];
  });
}

/** Asking somebody for their time is not free, an elder's least of all; a ride the money does not cover weighs more than moving an outing. */
const ASKING = 5, ASKING_ELDER = 15, SHORT_RIDE = 30;

/** The adult with the least on them who has nothing recorded at that hour, an elder only when there is no one else. */
function whoTakes(
  t: FamilyOrTask, me: string, home: Home, tasks: readonly FamilyOrTask[], times: ReadonlyMap<string, readonly ProtectedLifeBlock[]>,
  refused: ReadonlySet<string>, load: WeeklyLoad = NO_LOAD, outcomes: Outcomes = NO_OUTCOMES,
): { userId: string; alias: string; asking: number } | null {
  const elder = new Set(home.members.filter((m) => resolveMemberLifeProfile(m).ageGroup === "elder").map((m) => m.userId));
  const topic: Topic = medical(t.title) ? "medicine" : "errand";
  const adults = sortByFairness(adultsOf(home).filter((a) => a.alias && !isVirtual(a.userId) && !refused.has(a.userId)), load, outcomes, topic);
  const busy = busySlots(adults.map((a) => a.userId), tasks, times);
  const who = freeFirst(t, me, adults.filter((a) => !elder.has(a.userId)), busy, outcomes, topic) ?? freeFirst(t, me, adults, busy, outcomes, topic);
  return who?.alias ? { userId: who.userId, alias: who.alias, asking: elder.has(who.userId) ? ASKING_ELDER : ASKING } : null;
}

/** Nobody can take it at its hour: say so, with the next hour somebody is free. */
export function nobodyFreeLines(
  tasks: readonly FamilyOrTask[], me: string, home: Home, times: ReadonlyMap<string, readonly ProtectedLifeBlock[]>,
): string[] {
  const adults = adultsOf(home);
  return needsAnother(tasks, me, home, times).flatMap((b) => {
    if (isSurprise(b.title)) return [];
    const busy = busySlots(adults.map((a) => a.userId), tasks.filter((t) => t !== b), times), long = b.endMin - b.startMin;
    const at = (m: number, skip: string) => freeAdult({ startMin: m, endMin: m + long }, skip, adults, busy);
    if (at(b.startMin, me)) return [];
    const head = `محدش فاضي الساعة ${clock(b.startMin)} لـ«${b.title}»`;
    for (let m = b.startMin + 30; m + long <= 22 * 60; m += 30) {
      const who = at(m, "");
      if (who) return [`${head}: أقرب ساعة فيها حد فاضي ${clock(m)} (${who.userId === me ? "إنت" : who.alias ?? "فرد من البيت"})، لو الميعاد ينفع يتغيّر.`];
    }
    return [`${head}، ولا بعدها في اليوم ده: لازم حد يعتذر عن ميعاده.`];
  });
}

/** النوم بيعدّي نص الليل: جزء في آخر اليوم وجزء في أوله. */
export function sleepBlocks(bed: unknown, wake: unknown): ProtectedLifeBlock[] {
  const b = minutes(bed), w = minutes(wake);
  if (b === null || w === null) return [];
  return b < w ? [{ startMin: b, endMin: w, reason: "rest" }] : [{ startMin: b, endMin: 1440, reason: "rest" }, { startMin: 0, endMin: w, reason: "rest" }];
}

const DOSE_MIN = 15;

/**
 * 8.3: أوقات محمية من اللي متخزن أصلاً. المنادي: نومه وجرعاته هو. الأولاد: حصصهم، للـadmin بس (نفس صلاحية الجدول).
 * بالغ تاني: نومه بس، ولو هو وافق (share_rest_times)؛ جرعاته عمرها ما تتقرا. قراية فشلت = من غير أوقات، زي الأول.
 */
async function protectedTimes(
  sb: SupabaseClient, userId: string, day: string, home: Home, timeZone: string, from: string, to: string,
): Promise<Map<string, ProtectedLifeBlock[]>> {
  const others = home.members.filter((m) => m.userId !== userId && !isVirtual(m.userId));
  // M2.1: كل قراية لجدول حد تاني بتعدّي من بوابة العيلة (الأولاد لولي الأمر، البالغ بموافقته على أوقات الراحة).
  const scope = await loadFamilyScope(sb, userId, home.sender.familyId ?? null);
  const kids = others.filter((m) => isMinorMeshMember(m) && scope.can(m.userId, "schedule"));
  const adultIds = others.filter((m) => !isMinorMeshMember(m) && scope.can(m.userId, "schedule")).map((m) => m.userId);
  const weekday = new Date(`${day}T12:00:00Z`).getUTCDay() || 7; // ISO زي الجدول
  const askSince = new Date(Date.now() - 48 * 3_600_000).toISOString();
  const [mine, shared, meds, school, adultAppts, askReplies] = await Promise.all([
    sb.from("zad_users").select("sleep_bed,sleep_wake").eq("id", userId).maybeSingle(),
    sb.from("zad_users").select("id,sleep_bed,sleep_wake").in("id", adultIds),
    sb.from("zad_pharmacy_items").select("dose_times,for_person").eq("user_id", userId).limit(100),
    sb.from("family_school_timetable").select("member_id,starts_at,ends_at").eq("weekday", weekday).in("member_id", kids.map((m) => m.memberId)),
    adultIds.length
      ? sb.from("zad_appointments").select("user_id,starts_at").in("user_id", adultIds).eq("status", "upcoming")
        .gte("starts_at", from).lte("starts_at", to).limit(60)
      : { data: [], error: null },
    others.length
      ? sb.from("zad_agent_handoffs").select("to_user_id,status,payload,created_at").eq("handoff_kind", "agent_ask")
        .eq("from_user_id", userId).in("to_user_id", others.map((m) => m.userId)).in("status", ["done", "declined"])
        .gte("created_at", askSince).order("created_at", { ascending: false }).limit(20)
      : { data: [], error: null },
  ]);
  const out = new Map<string, ProtectedLifeBlock[]>();
  const add = (id: string, blocks: ProtectedLifeBlock[]) => out.set(id, [...(out.get(id) ?? []), ...blocks]);
  type Sleep = { id: string; sleep_bed?: string | null; sleep_wake?: string | null };
  const me = mine.data as Sleep | null;
  add(userId, sleepBlocks(me?.sleep_bed, me?.sleep_wake));
  for (const r of (shared.data ?? []) as Sleep[]) add(r.id, sleepBlocks(r.sleep_bed, r.sleep_wake));
  for (const r of (meds.data ?? []) as Array<{ dose_times?: string | null; for_person?: string | null }>) {
    if (r.for_person) continue;
    for (const t of String(r.dose_times ?? "").split(",").map(minutes)) {
      if (t !== null) add(userId, [{ startMin: t, endMin: Math.min(1440, t + DOSE_MIN), reason: "meds" }]);
    }
  }
  for (const r of (school.data ?? []) as Array<{ member_id: string; starts_at: string; ends_at: string }>) {
    const kid = kids.find((m) => m.memberId === r.member_id), a = minutes(r.starts_at), b = minutes(r.ends_at);
    if (kid && a !== null && b !== null) add(kid.userId, [{ startMin: a, endMin: b, reason: "study" }]);
  }
  if (!adultAppts.error) {
    const hhmm = new Intl.DateTimeFormat("en-GB", { timeZone, hour: "2-digit", minute: "2-digit", hourCycle: "h23" });
    for (const r of (adultAppts.data ?? []) as Array<{ user_id: string; starts_at: string }>) {
      const ms = Date.parse(String(r.starts_at));
      if (!Number.isFinite(ms) || civilDateIn(timeZone, ms) !== day) continue;
      const startMin = minutes(hhmm.format(ms));
      if (startMin !== null) add(r.user_id, [{ startMin, endMin: Math.min(1440, startMin + 60), reason: "rest" }]);
    }
  }
  if (!askReplies.error) {
    type AskReply = {
      to_user_id: string; status: string;
      payload?: { answer?: unknown; question?: unknown } | null; created_at?: string;
    };
    const latest = ((askReplies.data ?? []) as AskReply[])
      .toSorted((a, b) => String(b.created_at ?? "").localeCompare(String(a.created_at ?? "")));
    const seen = new Set<string>();
    for (const r of latest) {
      if (seen.has(r.to_user_id)) continue;
      const askedMs = Date.parse(String(r.created_at ?? ""));
      const askedDay = civilDateIn(timeZone, Number.isFinite(askedMs) ? askedMs : Date.now());
      const blocks = busyFromAskReply(String(r.status ?? ""), String(r.payload?.answer ?? ""), {
        question: r.payload?.question === undefined ? undefined : String(r.payload?.question ?? ""),
        planDay: day,
        askedDay,
      });
      if (blocks.length) {
        seen.add(r.to_user_id);
        add(r.to_user_id, blocks);
      }
    }
  }
  return out;
}

/** الحساب نفسه للعرض وللتنفيذ: التنفيذ بيعيده بدل ما يصدّق اللي الموديل بيقوله. */
async function buildDay(
  sb: SupabaseClient, userId: string, day: string, noon: number, home: Home | null, said: Said, refused: ReadonlySet<string>,
): Promise<string | DayBuilt> {

  const { data: me, error: meErr } = await sb.from("family_members").select("family_id,role")
    .eq("user_id", userId).eq("is_home", true).maybeSingle();
  if (meErr) return "مرفوض: مقدرتش أقرا عيلتك، جرّب تاني.";
  // No home on Zad is still a day to plan: no driver trips, staff, chores or two-adult approval.
  const family: string = me?.family_id ?? "", none = { data: [], error: null };
  if (await isMinorAccount(sb, userId, me?.role)) return "مرفوض: ده حساب طفل/قاصر.";

  // يوم ونص قبل وبعد: أي منطقة زمنية جواهم، وbuildFamilyDay بيسيب اليوم المحلي بس.
  const from = new Date(noon - 36 * 3_600_000).toISOString(), to = new Date(noon + 36 * 3_600_000).toISOString();
  const { data: user } = await sb.from("zad_users").select("timezone,country").eq("id", userId).maybeSingle();
  const timeZone = user?.timezone ||
    String((await sb.rpc("zad_market_timezone", { p_country: user?.country ?? null })).data ?? "") || "Africa/Cairo";
  const [appts, trips, drivers, state] = await Promise.all([
    sb.from("zad_appointments").select("id,title,kind,starts_at,for_person,expected_cost").eq("user_id", userId)
      .eq("status", "upcoming").gte("starts_at", from).lte("starts_at", to).limit(30),
    family
      ? sb.from("zad_trips").select("id,title,at,staff_id").eq("family_id", family).eq("status", "pending").gte("at", from).lte("at", to).limit(30)
      : none,
    family ? sb.from("zad_household_staff").select("id,label").eq("family_id", family).eq("kind", "driver").not("user_id", "is", null).limit(10) : none,
    sb.rpc("zad_budget_state", { p_user: userId, p_tz: timeZone }),
  ]);
  if (appts.error || trips.error || drivers.error) return "مرفوض: مقدرتش أقرا مواعيد اليوم ده، جرّب تاني.";

  const budget = state.error ? null : state.data as {
    available?: number | null; currency?: string | null; days_left?: number | null; committed?: number | null;
    committed_items?: Array<{ appointment_id?: string; amount?: number }>;
  } | null;
  // What the customer says they have wins; a different record is shown beside it.
  // The state already set aside the fee of every coming appointment; this day's own fees are counted in the plan, so they come back.
  const ofDay = new Set((appts.data ?? []).filter((a) => civilDateIn(timeZone, Date.parse(String(a.starts_at))) === day).map((a) => a.id));
  const reserved = (budget?.committed_items ?? []).reduce((n, i) => n + (i.appointment_id && ofDay.has(i.appointment_id) ? Number(i.amount) || 0 : 0), 0);
  const recorded = budget?.available == null ? null : budget.available + reserved;
  const own = said.available !== null && said.available !== recorded;
  const money: Money = {
    available: own ? said.available : recorded, ...(own && { recorded }), daysLeft: budget?.days_left ?? null, committed: Math.max(0, (Number(budget?.committed) || 0) - reserved), currency: budget?.currency ?? "",
  };
  // Somebody with no account still has a day. A home that could not be read stays unread.
  if (home || !family) {
    const names = [
      ...said.appointments.map((a) => a.forPerson), ...said.needs.map((n) => n.forPerson), ...said.busy.map((b) => b.who), said.carWith,
      ...(appts.data ?? []).map((a) => a.for_person as string | null),
    ];
    home = await withPeople(sb, userId, home, names);
  }
  const input = {
    familyId: family || userId, me: userId, day, timeZone,
    appts: (appts.data ?? []) as DayAppt[], trips: (trips.data ?? []) as DayTrip[], drivers: (drivers.data ?? []) as DayDriver[],
    available: money.available, currency: money.currency,
    members: home ? [{ ...home.sender, label: home.sender.label ?? "العميل" }, ...home.members.filter((m) => m.userId !== userId)] : [],
  };
  const problem = buildFamilyDay(input);
  // «ابني» on a record and «ابنك» from the sentence are one person with no account.
  problem.tasks = problem.tasks.map((t) => {
    const m = t.subjectName ? saidMember(t.subjectName, userId, home) : null;
    return m && isVirtual(m.userId) ? { ...t, subjectName: m.alias ?? t.subjectName } : t;
  });
  // A said name is written as the member it means; the customer's own things have no name.
  const named = (name: string | null) => {
    const m = name && saidMember(name, userId, home);
    return m ? m.userId === userId ? null : m.alias ?? name : name;
  };
  const words = saidRows({ ...said, appointments: said.appointments.map((a) => ({ ...a, forPerson: named(a.forPerson) })) }, day);
  const costs = new Map([...input.appts, ...words].map((a) => [`appt:${a.id}`, a.expected_cost]));
  const fromWords: DayBuilt["said"] = { added: [], costs: [], met: [], others: [] };
  const open = problem.tasks.filter((t) => t.id.startsWith("appt:")), medical = (t: FamilyOrTask) => t.priorityTier === "fixed_critical" || isMedical(t.title);
  // Who the customer said takes an appointment, by task.
  const helpers = new Map<string, string>();
  for (const s of buildFamilyDay({ ...input, timeZone: "UTC", appts: words, trips: [], drivers: [] }).tasks) {
    // The same person within an hour is the recorded one, once. A doctor is never taken for something else.
    const i = open.findIndex((t) => plain(named(t.subjectName) ?? "") === plain(s.subjectName) && Math.abs(t.startMin - s.startMin) <= 60 && medical(t) === medical(s));
    const [t] = i < 0 ? [] : open.splice(i, 1);
    const helper = said.appointments[Number(s.id.slice("appt:said".length))]?.takenBy;
    if (helper) helpers.set((t ?? s).id, helper);
    if (!t) { fromWords.added.push(s); continue; }
    fromWords.met.push(t);
    if (costs.get(t.id) == null && costs.get(s.id) != null) {
      t.estimatedCost = s.estimatedCost;
      costs.set(t.id, costs.get(s.id)!);
      fromWords.costs.push(t);
    }
  }
  problem.tasks = [...problem.tasks, ...fromWords.added]
    .map((t) => {
      if (!t.id.startsWith("appt:")) return t;
      const fixed = isClinicFixed(t.title) ? { ...t, priorityTier: "fixed_critical" as const, reschedulable: false } : t;
      return isParentsMeeting(fixed.title) ? { ...fixed, subjectNotPresent: true } : fixed;
    })
    .sort((a, b) => a.startMin - b.startMin || (a.id < b.id ? -1 : 1));
  let times = new Map<string, ProtectedLifeBlock[]>();
  // الميعاد اللي for_person بتاعه يطابق فرد واحد بالظبط بيتربط بيه، فأوقات راحته ما بتتخبطش. غير كده زي ما هو.
  if (home) {
    problem.tasks = problem.tasks.map((t) => {
      if (!t.id.startsWith("appt:")) return t;
      const m = uniqueMember(t.subjectName, home);
      // من غير اسم = ميعاد المنادي نفسه. اسم مش معروف = ولا حد، فأوقات المنادي ماتتحسبش على ميعاد غيره.
      // An adult's event is their own time, so two adults busy at once is not a clash. A child still needs the caller.
      const ownerUserId = !t.subjectName || (m && isMinorMeshMember(m)) ? userId : m?.userId ?? `person:${plain(t.subjectName)}`;
      return { ...t, ownerUserId, participantUserIds: m ? [m.userId] : t.subjectName ? [] : [userId] };
    });
    times = await protectedTimes(sb, userId, day, home, timeZone, from, to).catch(() => new Map<string, ProtectedLifeBlock[]>());
    problem.members = problem.members.map((m) => {
      const protectedBlocks = times.get(m.userId) ?? [];
      return protectedBlocks.length ? { ...m, lifeProfile: { ...resolveMemberLifeProfile(m), energyWindow: { protectedBlocks } } } : m;
    });
  }
  const unknown: string[] = [];
  for (const b of said.busy) {
    const m = saidMember(b.who, userId, home);
    if (!m) { unknown.push(b.who); continue; }
    times.set(m.userId, [...(times.get(m.userId) ?? []), ...sleepBlocks(b.from, b.to).map((x) => ({ ...x, reason: "quiet" as const }))]);
    fromWords.others.push(`وقت${m.userId === userId ? "ك" : ` ${m.alias ?? b.who}`} مشغول من ${clock(minutes(b.from)!)} لـ${clock(minutes(b.to)!)}`);
  }
  const today = civilDateIn(timeZone, Date.now());
  const nowMin = day === today
    ? minutes(new Intl.DateTimeFormat("en-GB", { timeZone, hour: "2-digit", minute: "2-digit", hourCycle: "h23" }).format(Date.now())) ?? 0
    : 0;
  const needs = await loadDayNeeds(sb, {
    userId, familyId: family, day, today, timeZone, home, currency: money.currency, country: user?.country, rides: problem.resources.length > 0 || said.carWith !== null,
    said: said.needs.map((n) => ({ ...n, forPerson: named(n.forPerson) })),
  }).catch((): DayNeeds => ({ needs: [], more: 0, missing: ["أدوية البيت ومخزنه"], ride: null, matters: [] }));
  needs.missing.push(...problem.tasks.filter((t) => t.priorityTier === "fixed_critical" && costs.get(t.id) == null).map((t) => `تكلفة «${t.title}»`));
  // The helper the customer named takes it when they are a free adult; otherwise the plan says why not.
  const byName: Array<Omit<Given, "instead">> = [], helped = new Set<string>();
  for (const [id, name] of helpers) {
    const t = problem.tasks.find((x) => x.id === id), m = saidMember(name, userId, home);
    if (!t) continue;
    if (!m) { unknown.push(name); continue; }
    if (m.userId === t.participantUserIds?.[0]) continue;
    const member = home?.members.find((x) => x.userId === m.userId), alias = m.userId === userId ? "إنت" : m.alias ?? name;
    const taken = refused.has(m.userId) || (member && isMinorMeshMember(member)) ||
      busySlots([m.userId], problem.tasks.filter((x) => x !== t), times)[m.userId].some((b) => b.startMin < t.endMin && t.startMin < b.endMin);
    if (taken) { fromWords.others.push(`${alias} ما ينفعش ياخد «${t.title}» الساعة ${clock(t.startMin)}`); continue; }
    t.ownerUserId = m.userId;
    helped.add(t.id);
    if (m.userId !== userId && !isSurprise(t.title)) byName.push({ named: true, task: t, who: { userId: m.userId, alias } });
    fromWords.others.push(`«${t.title}» مع ${alias} زي ما قلت`);
  }
  // The house driver's rules stay as they are; without one, who has the car decides who takes a child or an elder.
  const holder = said.carWith === null ? null : saidMember(said.carWith, userId, home);
  const ridesAt = (tasks: readonly FamilyOrTask[]) =>
    said.carWith !== null && home && !problem.resources.length ? planRides({ tasks, home, times, refused, holder: holder?.userId ?? null })
      .filter((r) => !helped.has(r.task.id)) : [];
  const ridesFor = (baseTasks: readonly FamilyOrTask[], planAssignments: readonly TaskAssignment[]) =>
    ridesAt(baseTasks.flatMap((t) => {
      const a = planAssignments.find((x) => x.taskId === t.id);
      return !a || a.action === "defer" ? [] : [{ ...t, startMin: a.assignedStartMin, endMin: a.assignedEndMin }];
    }));
  const car = holder?.userId === userId ? "معاك" : `مع ${holder?.alias ?? said.carWith}`;
  if (ridesAt(problem.tasks).length) {
    fromWords.others.push(`العربية ${car}`);
    if (!holder) unknown.push(said.carWith!);
  }
  if (home) needs.missing.push(...unknown.map((name) => `مين «${name}» في أفراد البيت`));
  const [load, outcomes]: [WeeklyLoad, Outcomes] = home
    ? await Promise.all([loadWeeklyLoad(sb, home, family, Date.now()).catch(() => NO_LOAD), loadOutcomes(sb, home, family, Date.now())])
    : [NO_LOAD, NO_OUTCOMES];
  const rest = { family, home, times, needs, money, nowMin, today, timeZone, costs, car, said: fromWords, load, outcomes, ridesFor };
  if (problem.tasks.length === 0) {
    if (!needs.needs.length && !needs.missing.length && !needs.matters.length) return familyDayText([], [], 0);
    return { ...rest, problem, rides: [], given: [], assignments: [], collisions: [], solverAlternatives: [], asIsFallback: null };
  }
  // A child or an elder goes to the doctor with the house driver, so a trip at that hour is a clash.
  if (problem.resources.length) {
    problem.tasks = problem.tasks.map((t) => {
      const m = t.priorityTier === "fixed_critical" && problem.members.find((x) => x.userId === t.participantUserIds?.[0]);
      return m && (isMinorMeshMember(m) || resolveMemberLifeProfile(m).ageGroup === "elder") ? { ...t, needsDriver: true } : t;
    });
  }

  const runSolver = async (p: FamilyOrProblem) => {
    let solved = await solveFamilyScheduleConflictsMilp(p, { maxAlternatives: 4 }); // ZAD_OR_MILP: OFF = نفس المحرك
    // The driver cannot reach it even after moving trips: look again with an outside ride at the price of the last one.
    if (solved.ok && solved.optimalPlan.assignments.some((a) => a.action === "defer" && p.tasks.some((t) => t.id === a.taskId && t.needsDriver))) {
      const withRide = { ...p, tasks: p.tasks.map((t) => t.needsDriver ? { ...t, delegateTransportCost: needs.ride ?? 0 } : t) };
      solved = await solveFamilyScheduleConflictsMilp(withRide, { maxAlternatives: 4 });
    }
    return solved;
  };
  const deferredCount = (a: readonly TaskAssignment[]) => a.filter((x) => x.action === "defer").length;
  const movesExternal = (a: readonly TaskAssignment[]) =>
    a.some((x) => (x.action === "shift" || x.action === "defer") && isExternallyFixed(x.taskTitle));

  /** Who drives, the hours and the money for one way of sharing the day: they are decided together, not one after the other. */
  const share = async (asIs: readonly FamilyOrTask[]) => {
    const owned = (rides: readonly Ride[]) => asIs.map((t) => ({ ...t, ownerUserId: rides.find((r) => r.task.id === t.id)?.task.ownerUserId ?? t.ownerUserId }));
    const fares = (rides: readonly Ride[]) => rides.filter((r) => !r.who).length * (needs.ride ?? 0);
    const solve = async (rides: readonly Ride[]) => {
      const p = { ...problem, tasks: owned(rides) };
      if (money.available !== null) p.budgetHeadroom = headroom(money.available - fares(rides), needs.needs, p.tasks);
      // Lock external institution dates first; unlock them only if locking leaves more tasks postponed.
      const hasUnlockableExt = p.tasks.some((t) => t.reschedulable && isExternallyFixed(t.title));
      const pLocked = hasUnlockableExt
        ? { ...p, tasks: p.tasks.map((t) => t.reschedulable && isExternallyFixed(t.title) ? { ...t, reschedulable: false } : t) }
        : p;
      let solved = await runSolver(pLocked);
      if (solved.ok && hasUnlockableExt && deferredCount(solved.optimalPlan.assignments) > 0) {
        const unlocked = await runSolver(p);
        if (unlocked.ok && deferredCount(unlocked.optimalPlan.assignments) < deferredCount(solved.optimalPlan.assignments)) {
          solved = unlocked;
        }
      }
      if (!solved.ok) return solved.messageAr;
      const { assignments, score } = solved.optimalPlan;
      // The car may be free, or not, at the hour the solver gave.
      const then = ridesFor(asIs, assignments);
      return { problem: p, tasks: owned(then), rides: then, assignments, score, collisions: solved.collisions, alternatives: solved.alternativePlans };
    };
    const before = ridesAt(asIs);
    let day = await solve(before);
    if (typeof day !== "string" && fares(day.rides) !== fares(before)) day = await solve(day.rides);
    if (typeof day === "string") return day;
    const spent = [...needs.needs.map((n) => n.price ?? 0), ...day.assignments.map((a) => a.totalCost), fares(day.rides)].reduce((n, x) => n + x, 0);
    const outside = day.rides.filter((r) => !r.who).length, short = money.available !== null && spent > money.available;
    return { ...day, fares: fares(day.rides), short, value: day.score - outside * (outsideRidePenalty(needs.ride ?? 0) + (short ? SHORT_RIDE : 0)) };
  };

  const asIs = await share(problem.tasks);
  if (typeof asIs === "string") return `مرفوض: ${asIs}`;
  // A child's event the caller cannot reach: with another adult when the whole day is better for it, else it stays as it is.
  let best = asIs, tasks: readonly FamilyOrTask[] = problem.tasks, taken: Array<Omit<Given, "instead">> = [];
  for (const t of home ? needsAnother(asIs.tasks, userId, home, times) : []) {
    const kid = home!.members.find((m) => m.userId === t.participantUserIds?.[0]);
    if (!kid || !isMinorMeshMember(kid) || isSurprise(t.title)) continue;
    const who = whoTakes(t, userId, home!, best.tasks, times, refused, load, outcomes);
    if (!who) continue;
    const shared = tasks.map((x) => x.id === t.id ? { ...x, ownerUserId: who.userId } : x), next = await share(shared);
    if (typeof next === "string") continue;
    // Prefer keeping an external date (even by asking an adult) unless doing so deepens a budget shortfall or puts an elder in an outside ride.
    const keepsExternal = movesExternal(best.assignments) && !movesExternal(next.assignments) &&
      !(next.short && next.fares > best.fares) && !(who.asking >= ASKING_ELDER && next.fares > best.fares);
    const better = saidBusy(times, userId, t) || keepsExternal || next.value - who.asking > best.value, given = [...taken, { task: t, who }];
    if (!better || next.assignments.some((a) => a.action !== "keep" && given.some((g) => g.task.id === a.taskId))) continue;
    [best, tasks, taken] = [next, shared, given];
  }
  const other = asIs.assignments.filter((a) => a.action !== "keep" && !best.assignments.some((b) => b.taskId === a.taskId && b.action === a.action))
    .map((a) => LINE_BY_ACTION[a.action](a.taskTitle, clock(a.assignedStartMin)).replace("اتقترح ", ""));
  const cheaper = Math.round(best.fares - asIs.fares);
  const instead = other.length ? `${other.join("، ")}${cheaper > 0 ? `، وأوفر بـ${cheaper}` : ""}` : "";
  // The clashes are the day's own, before anybody helped. The money clash is written in dayLines, where the needs count too.
  const collisions = [
    ...asIs.collisions.filter((c) => c.kind !== "budget_collision"),
    ...asIs.tasks.filter((t) => t.id.startsWith("appt:") && t.priorityTier !== "work_commitment" && saidBusy(times, t.ownerUserId, t)).map((t) => ({
      detailAr: `«${t.title}» الساعة ${clock(t.startMin)} في وقت ${t.ownerUserId === userId ? "إنت" : home?.members.find((m) => m.userId === t.ownerUserId)?.alias ?? "فرد من البيت"} مشغول فيه.`,
    })),
  ];
  return {
    ...rest, problem: { ...best.problem, tasks: best.tasks }, rides: best.rides,
    given: [...byName.map((g) => ({ ...g, instead: "" })), ...taken.map((g) => ({ ...g, instead }))], assignments: best.assignments, collisions,
    solverAlternatives: best.alternatives,
    asIsFallback: taken.length > 0 ? { tasks: asIs.tasks, assignments: asIs.assignments, rides: asIs.rides, alternatives: asIs.alternatives } : null,
  };
}

export async function execFamilyDay(
  sb: SupabaseClient, userId: string, input: Record<string, unknown>, ctx?: RunContext, port: DayHandoffPort = supabaseDayPort(sb), act?: Act,
  /** The card's read of the same computation: the day's clashes, its ranked options, the key apply must echo, and who was already asked. */
  peek?: (d: { collisions: string[]; options: readonly RankedOption[]; listKey: string; asked: number }) => void,
): Promise<string> {
  if (!familyMeshEnabled()) return "مرفوض: ترتيب يوم العيلة مش متاح دلوقتي.";
  const action = String(input?.action ?? "plan");
  if (action !== "plan" && action !== "apply") return "مرفوض: action لازم plan أو apply.";
  const day = String(input?.day ?? "").trim();
  const noon = Date.parse(`${day}T12:00:00Z`);
  if (!/^\d{4}-\d{2}-\d{2}$/.test(day) || !Number.isFinite(noon)) return "مرفوض: day لازم YYYY-MM-DD.";
  const rawOpt = input?.option;
  const optNum = rawOpt === undefined || rawOpt === null ? 1 : Number(rawOpt);
  if (!Number.isInteger(optNum) || optNum < 1 || optNum > 3) return "مرفوض: option لازم رقم من ١ لـ٣.";
  if (action === "apply" && !isExplicitApproval(ctx?.said)) {
    return "مرفوض: لازم موافقة العميل الصريحة في رسالته الحالية. اعرض الخطة (action=plan) واسأله الأول.";
  }
  const said = readSaid(input?.said);
  if (typeof said === "string") return `مرفوض: ${said}.`;
  const unsaid = await unsaidNumbers(sb, userId, said, ctx?.said ?? "");
  if (unsaid.length) return `مرفوض: العميل ماقالش الرقم ده: ${unsaid.join("، ")}. ماتحطّش رقم من عندك: سيبه فاضي، أو اسأل العميل عنه بالأرقام.`;
  // قراءة الأعضاء فشلت أو فاضية: الخطة زي الأول (home=null).
  const real = await port.household(userId).catch(() => null);
  const asked = real ? await port.dayParts(userId, day).catch(() => null) : [];
  const refused = new Set((asked ?? []).filter((r) => r.status === "declined").map((r) => r.to));
  const built = await buildDay(sb, userId, day, noon, real, said, refused);
  if (typeof built === "string") return action === "apply" && !built.startsWith("مرفوض") ? "مرفوض: مفيش خطة ليوم ده تتبعت." : built;
  const { problem, home } = built;
  const { assignments, times, notes } = home
    ? withoutRefusers(day, built, home, refused)
    : { assignments: built.assignments, times: built.times, notes: [] as string[] };

  // 9.2: بند تكلفته من حد البيت وطالع محتاج مسؤولين اتنين، فالخطة ماتتقدمش على إنها متقررة.
  const line = built.family ? await twoOkAbove(sb, built.family) : null;
  const overFor = (aList: readonly TaskAssignment[]) => {
    const cList = [...aList.map((a) => ({ name: a.taskTitle, cost: a.totalCost })), ...built.needs.needs.map((n) => ({ name: n.name, cost: n.price ?? 0 }))];
    return cList.filter((c) => needsTwoOk(line, c.cost));
  };
  const ruleFor = (over: ReadonlyArray<{ name: string; cost: number }>) =>
    over.length ? `\n${over.map((c) => `«${c.name}» (${c.cost})`).join("، ")}: ${twoOkNote(line!)}` : "";

  const errand = planErrand({
    needs: built.needs.needs, tasks: problem.tasks, assignments, me: userId, home, times, refused, nowMin: built.nowMin, load: built.load, outcomes: built.outcomes,
  });
  const activeRides = (rawRides: readonly Ride[], aList: readonly TaskAssignment[]) =>
    rawRides.flatMap((r) => {
      const a = aList.find((x) => x.taskId === r.task.id);
      return !a || a.action === "defer" ? [] : [{ ...r, task: { ...r.task, startMin: a.assignedStartMin, endMin: a.assignedEndMin } }];
    });
  const rides = activeRides(built.rides, assignments);
  const more = dayLines({ day, me: userId, money: built.money, found: built.needs, errand, tasks: problem.tasks, assignments, rides, car: built.car });
  const collisions = [...built.collisions, ...more.clash.map((detailAr) => ({ detailAr }))];
  const someoneAsked = built.given.length > 0 ||
    rides.some((r) => r.who !== null && r.who.userId !== userId) ||
    (errand?.who !== null && errand?.who !== undefined && errand.who.userId !== userId);
  const hasDecision = collisions.length > 0 || someoneAsked;

  const rankedOptions = buildRankedOptions({
    day, me: userId, tasks: problem.tasks, needs: built.needs, money: built.money, costs: built.costs,
    home, times, refused, nowMin: built.nowMin, load: built.load, outcomes: built.outcomes, ridesFor: built.ridesFor,
    best: { tasks: problem.tasks, assignments, rides, errand, given: built.given },
    solverAlternatives: built.solverAlternatives,
    asIsFallback: built.asIsFallback,
  });
  const visibleOptions: readonly RankedOption[] = hasDecision ? rankedOptions : rankedOptions.slice(0, 1);

  const bundleFor = async (opt: RankedOption) => {
    const optOver = overFor(opt.assignments);
    const optRides = activeRides(opt.rides, opt.assignments);
    const goes = optRides.flatMap((r) => r.who ? [{ userId: r.who.userId, line: ridePart(r) }] : []);
    for (const { task: t, who } of opt.given) {
      const outside = optRides.some((r) => r.task.id === t.id && !r.who);
      goes.push({ userId: who.userId, line: `«${t.title}» مع ${t.subjectName} الساعة ${clock(t.startMin)}${outside ? " بتوصيلة خارجية" : ""}` });
    }
    if (opt.errand?.who) goes.push({ userId: opt.errand.who.userId, line: await errandPart(sb, built.family, { ...opt.errand, who: opt.errand.who }) });
    const mine = !act || !home ? [] : await ownSteps(sb, {
      userId, familyId: built.family, day, today: built.today, nowMin: built.nowMin, timeZone: built.timeZone, costs: built.costs, assignments: opt.assignments,
      needs: built.needs.needs, waits: (name) => optOver.some((c) => c.name === name),
      isOthers: (subject) => {
        const m = uniqueMember(subject, home);
        return !!m && !isVirtual(m.userId) && !isMinorMeshMember(m);
      },
    });
    const all = home ? memberParts(day, opt.assignments, home, refused, goes, mine.map((s) => s.line)) : { parts: [], minors: [], key: "" };
    const parts = all.parts.filter((p) => !isVirtual(p.userId));
    const tell = all.parts.filter((p) => isVirtual(p.userId)).map((p) => `بلّغ ${p.alias} بنفسك (مش على زاد): ${p.lines.join("، ")}.`);
    // What each one is asked to take and at what hour, so dayChange.ts can tell when the record moves.
    const iso = (min: number) => {
      const local = Date.parse(`${day}T00:00:00Z`) + min * 60_000;
      return new Date(local - tzOffsetMin(new Date(local), built.timeZone) * 60_000).toISOString();
    };
    const takes = new Map<string, Map<string, AgreedTask>>();
    const take = (who: string | undefined, id: string, title: string, start: number, end: number) => {
      if (!who || !/^appt:(?!said\d)/.test(id) || isSurprise(title)) return;
      const was = problem.tasks.find((t) => t.id === id)?.startMin;
      const mineOf = takes.get(who) ?? new Map<string, AgreedTask>();
      takes.set(who, mineOf.set(id.slice(5), { id: id.slice(5), title, start: iso(start), end: iso(end), ...(was !== undefined && was !== start && { was: iso(was) }) }));
    };
    for (const a of opt.assignments) {
      if (a.action !== "defer" && home) take(uniqueMember(a.subjectName ?? null, home)?.userId, a.taskId, a.taskTitle, a.assignedStartMin, a.assignedEndMin);
    }
    for (const r of optRides) take(r.who?.userId, r.task.id, r.task.title, r.task.startMin, r.task.endMin);
    for (const { task: t, who } of opt.given) take(who.userId, t.id, t.title, t.startMin, t.endMin);
    return { over: optOver, rule: ruleFor(optOver), mine, parts, minors: all.minors, tell, rawKey: all.key, takes };
  };

  const bundles = await Promise.all(visibleOptions.map(bundleFor));
  // Single plan_key covering all visible options and the day's tasks so any list change invalidates apply for option 1..3.
  const taskSig = problem.tasks.map((t) => `${t.id}:${t.startMin}:${t.endMin}`).join(",");
  const optsSig = visibleOptions.map((o, idx) =>
    `${idx}:${o.assignments.map((a) => `${a.taskId}:${a.action}:${a.assignedStartMin}`).join(",")}:${bundles[idx].rawKey}`
  ).join(";");
  let kh = 2166136261;
  for (const c of `${day}|${taskSig}|${optsSig}`) kh = Math.imul(kh ^ c.charCodeAt(0), 16777619) >>> 0;
  const listKey = kh.toString(36);

  peek?.({ collisions: collisions.map((c) => c.detailAr), options: visibleOptions, listKey, asked: asked?.length ?? 0 });
  if (action === "plan") {
    const primary = bundles[0] ?? { over: [], rule: ruleFor(overFor(assignments)), mine: [], parts: [], minors: [], tell: [], rawKey: "" };
    const { parts, mine, tell, rule } = primary;
    const anyActionable = bundles.some((b) => b.parts.length > 0 || b.mine.length > 0);
    const free = home ? [...freeAdultLines(problem.tasks, userId, home, times, built.outcomes), ...nobodyFreeLines(problem.tasks, userId, home, times)] : [];
    const words = saidLines({ ...built.said, needs: built.needs.needs, money: built.money });
    const given = built.given.map(({ task: t, who, instead }) =>
      `«${t.title}» ممكن يروحه ${who.alias} مع ${t.subjectName} في ميعاده ${clock(t.startMin)}: مفيش حاجة متسجّلة وقتها، ومحتاج موافقتهم${instead && `. لو ماينفعش: ${instead}`}`
    );
    const ranked = rankedOptionsLines(visibleOptions, built.money.currency, hasDecision);
    const fixedAsk = externalFixedQuestions(assignments);
    const impact = hasDecision
      ? personImpactLines({
        me: userId, home, tasks: problem.tasks, assignments, rides, errand, given: built.given,
      })
      : [];
    const text = [
      familyDayText(collisions, assignments, problem.tasks.length, [...given, ...more.plan]) + rule,
      ...fixedAsk,
      ...free, ...notes, ...more.after, ...ranked, ...impact, ...words, ...tell,
    ].join("\n");
    const own = mine.length ? `\nنصيب العميل لو وافق: ${mine.map((s) => s.line).join("، ")}.` : "";
    const optHint = visibleOptions.length > 1 ? " وoption=رقم الخطة (1..3)" : "";
    const how = ` نادي plan_family_day بـaction=apply وplan_key=${listKey}${optHint} وday=${day}${words.length ? " ونفس said بالحرف" : ""}.`;
    if (parts.length === 0 && own) return `${text}${own}\n${tell.length ? "محدش منهم على زاد فمفيش حاجة تتبعت: العميل يبلّغهم بنفسه." : "مفيش حاجة تتبعت لحد."} لو العميل وافق يتنفّذ نصيبه:${how} ماتقولش إنه اتنفّذ قبل النداء.`;
    if (parts.length === 0) {
      if (tell.length) return `${text}\nمحدش منهم على زاد فمفيش حاجة تتبعت: ماتعرضش تبعت، العميل يبلّغهم بنفسه.`;
      if (anyActionable) return `${text}\nلو العميل اختار خطة تانية من القايمة:${how} ماتقولش إنها اتنفّذت قبل النداء.`;
      return text;
    }
    const same = parts.filter((p) => unchanged(day, p, asked ?? [])), toAsk = parts.filter((p) => !same.includes(p));
    const kept = same.length ? `\nجزء ${same.map((p) => p.alias).join("، ")} زي ما هو ومتبعت قبل كده: مش هيتسأل تاني.` : "";
    if (toAsk.length === 0) return text + kept + (own && `${own} لو وافق:${how} ماتقولش إنه اتنفّذ قبل النداء.`);
    return `${text}${kept}${own}\nأجزاء الأفراد: ${toAsk.map((p) => `${p.alias}: ${p.lines.join("، ")}`).join(" | ")}.` +
      ` لو العميل وافق يتبعت لكل فرد جزؤه${own && " ويتنفّذ نصيبه هو"}:${how} ماتقولش إنها اتبعتت قبل النداء.`;
  }

  if (optNum > visibleOptions.length) return `مرفوض: مفيش خطة رقم ${optNum} في اليوم ده.`;
  const chosen = bundles[optNum - 1];
  const { parts, minors, tell, mine, rule, takes } = chosen;
  if (parts.length === 0 && tell.length && !mine.length) return ["مفيش جزء يتبعت: مفيش حد من دول على زاد، فمااتبعتش حاجة. دي الرسالة اللي العميل يبلّغها بنفسه:", ...tell].join("\n");
  if (parts.length === 0 && !mine.length) return "مرفوض: مفيش جزء لفرد بالغ تاني من العيلة يتبعت له في الخطة دي.";
  if (String(input?.plan_key ?? "") !== listKey) return "مرفوض: الخطة اتغيّرت من وقت ما اتعرضت. اعرضها من جديد (action=plan) وخد موافقته عليها.";

  const ownDone = act ? await runOwnSteps(mine, act) : [];
  if (parts.length === 0) return [...ownDone, tell.length ? "مفيش حد من الباقيين على زاد، فمااتبعتش حاجة. دي الرسالة اللي العميل يبلّغها بنفسه:" : "مااتبعتش حاجة لحد.", ...tell].join("\n") + rule;
  const sent: string[] = [], already: string[] = [], failed: string[] = [];
  const nowIso = new Date().toISOString();
  for (const p of parts) {
    try {
      if (asked === null) { failed.push(`${p.alias} (مقدرتش أتأكد إنها ماتبعتتش قبل كده)`); continue; }
      if (unchanged(day, p, asked)) { already.push(p.alias); continue; }
      const built2 = buildMemberAgentHandoff({
        sender: home!.sender, members: home!.members, targetHint: p.alias,
        message: partMessage(day, p),
        handoffKind: "errand", domain: "reminder", enableCalmMediation: false,
        extraPayload: {
          deliver_at: nowIso, plan_key: listKey, day, ...(optNum > 1 ? { option: optNum } : {}),
          ...(takes.has(p.userId) && { tasks: [...takes.get(p.userId)!.values()] }),
        },
      });
      if (!built2.ok) { failed.push(`${p.alias} (${built2.messageAr})`); continue; }
      const err = await port.insert(built2.handoff);
      if (err) failed.push(`${p.alias} (${err})`); else sent.push(p.alias);
    } catch (e) {
      failed.push(`${p.alias} (${e instanceof Error ? e.message : "خطأ"})`);
    }
  }
  if (sent.length && ctx) ctx.mutationCount++;
  if (sent.length) {
    await logPlanDecision(sb, userId, day, listKey, visibleOptions, bundles.map((b) => b.parts), optNum);
  }
  const out = [...ownDone, `اتسجّل للتوصيل (لسه ماوصلش، بيوصل لوحده على وكيل كل فرد خلال دقايق): ${sent.join("، ") || "ولا حد"}.`];
  if (already.length) out.push(`كان متسجّل قبل كده بنفس الكلام ومااتبعتش تاني: ${already.join("، ")}.`);
  if (failed.length) out.push(`فشل التسجيل لـ: ${failed.join("، ")}. ماتقولش إنه اتبعت لهم.`);
  if (minors.length) out.push(`مااتبعتش لقاصر: ${minors.join("، ")}.`);
  out.push(...tell);
  return out.join("\n") + rule;
}
