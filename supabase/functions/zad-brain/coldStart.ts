// E28-2: بداية باردة. عميل جديد بيتسأل سؤالين بس (الدخل/الميزانية + يوم القبض)، والباقي بيتعلّمه زاد بصمت
// من أول إشعارين. ممنوع أي سؤال تالت وقت البداية، واللي مش معروف بيفضل مقفول (خصوصية) من غير تخمين.

export const COLD_START_SILENT_NOTIFICATIONS = 2;
export const COLD_START_MAX_QUESTIONS = 2;

/** مفاتيح customer.missing_important اللي تتسأل وقت البداية، بالترتيب. */
const ESSENTIAL_ORDER = ["income_source", "pay_day"] as const;

export interface ColdStartInput {
  /** customer.missing_important */
  missing: readonly string[];
  /** عدد الإشعارات اللي زاد قراها للعميل ده لحد دلوقتي. */
  notificationsSeen: number;
  /** مفاتيح أسئلة البداية اللي اتبعتت فعلاً (zad_cold_start_asks). null = القراية فشلت ⇒ مفيش سؤال. */
  asked: readonly string[] | null;
}

export interface ColdStartPlan {
  /** لسه في البداية؟ */
  active: boolean;
  /** الأسئلة المسموحة دلوقتي (٠–٢)، من الأساسي بس. */
  ask: string[];
  /** الإشعار الجاي يتعلّم بصمت من غير ما يسأل العميل. */
  silentLearning: boolean;
}

export function coldStartPlan(input: ColdStartInput): ColdStartPlan {
  const essentialLeft = ESSENTIAL_ORDER.filter((k) => input.missing.includes(k));
  const asked = new Set(input.asked ?? []);
  const pending = essentialLeft.filter((k) => !asked.has(k));
  // البداية بتخلص لما السؤالين يبقوا معروفين أو اتسألوا، وزاد يشوف إشعارين: بعدها أسئلة الملف التانية بترجع.
  const active = pending.length > 0 || input.notificationsSeen < COLD_START_SILENT_NOTIFICATIONS;
  const budget = input.asked === null ? 0 : Math.max(0, COLD_START_MAX_QUESTIONS - asked.size);
  return {
    active,
    ask: pending.slice(0, budget),
    silentLearning: input.notificationsSeen < COLD_START_SILENT_NOTIFICATIONS,
  };
}
