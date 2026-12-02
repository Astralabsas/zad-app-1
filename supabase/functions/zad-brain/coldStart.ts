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
  /** كام سؤال بداية اتسأل فعلاً. */
  questionsAsked: number;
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
  const active = essentialLeft.length > 0 || input.notificationsSeen < COLD_START_SILENT_NOTIFICATIONS;
  const budget = Math.max(0, COLD_START_MAX_QUESTIONS - Math.max(0, input.questionsAsked));
  return {
    active,
    ask: essentialLeft.slice(0, budget),
    silentLearning: input.notificationsSeen < COLD_START_SILENT_NOTIFICATIONS,
  };
}
