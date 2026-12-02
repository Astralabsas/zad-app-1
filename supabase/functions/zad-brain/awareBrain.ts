// توصيل «العقل الواحد» (E28 تكامل): بداية باردة + خطة إنقاذ + مرض البيت. دوال صرفة على بيانات الـsnapshot،
// وindex.ts بيناديها. مفيش تنفيذ على فلوس هنا أبداً: خطة الإنقاذ اقتراح والعميل هو اللي يأكّد.
import { coldStartPlan, type ColdStartPlan } from "./coldStart.ts";
import { type Outflow, type OutflowKind, type RescuePlan, rescuePlan } from "./crisisPriority.ts";
import { monthRunway } from "./decisionImpact.ts";

// ── (أ) البداية الباردة ──────────────────────────────────────────────────────────
/** مصدر العدد: zad_notification_ingest_events للعميل (من غير المرفوض). null = القراية فشلت ⇒ مانفترضش، البداية فاضلة. */
export function coldStartFor(missing: unknown, notificationsSeen: number | null | undefined): ColdStartPlan {
  const list = Array.isArray(missing) ? missing.map(String) : [];
  const seen = Number.isFinite(Number(notificationsSeen)) && notificationsSeen !== null && notificationsSeen !== undefined
    ? Math.max(0, Number(notificationsSeen))
    : 0;
  // مفيش سجل بيقول كام سؤال بداية اتسأل، فـ0: الحد الأقصى (٢) بيتطبق على القايمة نفسها، ومحادثة واحدة = سؤال واحد خفيف.
  return coldStartPlan({ missing: list, notificationsSeen: seen, questionsAsked: 0 });
}

export function coldStartRule(snap: { cold_start?: Partial<ColdStartPlan> | null } | null | undefined): string {
  const cs = snap?.cold_start;
  if (!cs?.active) return "";
  const ask = Array.isArray(cs.ask) ? cs.ask : [];
  const askLine = ask.length
    ? `الأسئلة المسموحة دلوقتي بس: ${ask.join("، ")} (من cold_start.ask). سؤال واحد خفيف في الرد، ومن غير سؤال تالت أبداً.`
    : "مفيش ولا سؤال مسموح دلوقتي: ماتسألش حاجة عن العميل.";
  const silent = cs.silentLearning ? " أول إشعارين بيتعلّمهم زاد بصمت: ماتسألش عنهم ولا تعلّق عليهم." : "";
  return `**بداية العميل (cold_start)**: عميل جديد. ${askLine}${silent} أي حاجة مش معروفة (الاسم، النوع، العيلة، الشغل) تفضل مقفولة من غير تخمين، وماتسألش عنها دلوقتي.`;
}

// ── (ب) خطة الإنقاذ ────────────────────────────────────────────────────────────
type CommittedItem = { title?: string | null; amount?: number | null; kind?: string | null; next_due?: string | null };

const KIND_MAP: Record<string, OutflowKind> = {
  rent: "rent", installment: "installment", loan: "installment", bill: "bill", utility: "bill", electricity: "bill",
  water: "bill", gas: "bill", internet: "bill", phone: "bill", insurance: "bill", school: "school", tuition: "school",
  medicine: "medicine", grocery: "grocery", transport: "transport",
};

/** الالتزام المعروف بنوعه بيتصنّف؛ الاشتراك والموعد وأي نوع مش معروف = other (رفاهية: اقتراح تأجيل بس، العميل يقرر). */
export function outflowsFromCommitted(items: readonly CommittedItem[] | null | undefined): Outflow[] {
  return (items ?? []).map((i) => ({
    name: String(i.title ?? "").slice(0, 60) || "التزام",
    amount: Number(i.amount) || 0,
    kind: KIND_MAP[String(i.kind ?? "").toLowerCase()] ?? "other",
    due: i.next_due ?? null,
  })).filter((o) => o.amount > 0);
}

/**
 * available في الـsnapshot = remaining − committed، فالكاش قبل الالتزامات = available + committed (من غير عد مرتين).
 * الأزمة = monthRunway بتقول التزامات الدورة لوحدها أكبر من الكاش (verdict over). غير كده null: مفيش خطة.
 */
export function rescuePlanFor(input: {
  available: number | null | undefined;
  committed: number | null | undefined;
  daysLeft: number | null | undefined;
  items: readonly CommittedItem[] | null | undefined;
}): (RescuePlan & { suggestion_only: true }) | null {
  if (input.available === null || input.available === undefined) return null;
  const committed = Number(input.committed) || 0;
  const cash = Number(input.available) + committed;
  const runway = monthRunway({ cost: committed, available: cash, daysLeft: input.daysLeft });
  if (!runway || runway.verdict !== "over") return null;
  const plan = rescuePlan(cash, outflowsFromCommitted(input.items));
  if (!plan.crisis) return null;
  return { ...plan, suggestion_only: true };
}

/** أكشن `rescue_plan`: نفس حساب اللقطة من zad_budget_state بس، قراية من غير كتابة ولا موديل. */
export async function rescuePlanForUser(
  // deno-lint-ignore no-explicit-any
  sb: { rpc(fn: string, args: Record<string, unknown>): PromiseLike<{ data: any; error: { message: string } | null }> },
  userId: string,
): Promise<ReturnType<typeof rescuePlanFor>> {
  const { data, error } = await sb.rpc("zad_budget_state", { p_user: userId });
  if (error) throw new Error(error.message);
  return rescuePlanFor({
    available: data?.available ?? null,
    committed: data?.committed ?? 0,
    daysLeft: data?.days_left ?? 0,
    items: data?.committed_items ?? [],
  });
}

export function rescueRule(snap: { rescue_plan?: Partial<RescuePlan> | null } | null | undefined): string {
  const p = snap?.rescue_plan;
  if (!p?.crisis) return "";
  return "**خطة الإنقاذ (rescue_plan)**: الفلوس لحد القبض مش مغطّية الضروريات. اعرض على العميل خطة إنقاذ بضغطة كاقتراح قصير وهادي: " +
    "payNow ادفعه الأول، defer أجّله، uncovered محتاج قرار منه (تفاوض أو دخل إضافي)، وshortfall الناقص بالرقم. " +
    "**اقتراح بس**: ماتنفّذش ولا تسجّل ولا تأجّل أي دفع من نفسك، والعميل هو اللي يأكّد بضغطة. ماتتهمهوش ولا تعظ.";
}

// ── (ج) تعبان في البيت ─────────────────────────────────────────────────────────
export const ILLNESS_WINDOW_DAYS = 2;

export interface IllnessMedicine {
  category?: string | null;
  is_recurring?: boolean | null;
  is_private?: boolean | null;
  remaining_quantity?: number | null;
  daily_dose_count?: number | null;
  created_at?: string | null;
}
export interface IllnessAppointment { kind?: string | null; starts_at?: string | null; status?: string | null }

/**
 * «حد في البيت تعبان» = أقل افتراض ممكن، من إشارة صريحة بس:
 *  ١. دوا كورس حاد شغال: تصنيفه «مضاد حيوي» (الإشارة الوحيدة الصريحة للعلاج المؤقت؛ is_recurring افتراضيه false في الجدول
 *     فوحده مايدلّش على كورس)، مش متجدد صراحةً، لسه فيه كمية وجرعة يومية، واتضاف في آخر ١٤ يوم. دوا is_private ماتتحسبش.
 *  ٢. موعد kind = medical (مش ملغي) بيوم النهارده أو جوه ±٢ يوم.
 * مزمن، أو دوا مقفول، أو موعد غير طبي ⇒ false. الأثر الوحيد: نبرة لطيفة، مفيش اسم ولا تفاصيل بتتسرّب.
 */
export function householdIllness(input: {
  medicines: readonly IllnessMedicine[] | null | undefined;
  appointments: readonly IllnessAppointment[] | null | undefined;
  now: Date;
}): boolean {
  const day = 86400000;
  const nowMs = input.now.getTime();
  const course = (input.medicines ?? []).some((m) => {
    if (m.is_private !== false) return false; // مجهول أو مقفول = ماتحسبش
    if (m.category !== "مضاد حيوي" || m.is_recurring === true) return false;
    if (!(Number(m.remaining_quantity) > 0) || !(Number(m.daily_dose_count) > 0)) return false;
    const added = Date.parse(String(m.created_at ?? ""));
    return Number.isFinite(added) && nowMs - added <= 14 * day && added <= nowMs + day;
  });
  if (course) return true;
  return (input.appointments ?? []).some((a) => {
    if (a.kind !== "medical" || a.status === "cancelled") return false;
    const t = Date.parse(String(a.starts_at ?? ""));
    return Number.isFinite(t) && Math.abs(t - nowMs) <= ILLNESS_WINDOW_DAYS * day;
  });
}
