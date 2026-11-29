// P3.5: تقرير تغطية نطاق التوقعات الأسبوعي للمالك. المدخل خرج `zad_forecast_range_coverage` (آخر ٩٠ يوم)، والإرسال في
// zad-telegram-bot (?job=forecast_report) لشات الأدمن بس. دالة نقية: مافيش I/O.
// القاعدة: ماتتقالش تغطية من أقل من ٥ أحكام (enough=false) كأنها رقم يتعمل عليه، وبعيد عن الاسمي بأكتر من ١٥ نقطة = النطاق ضيق أو واسع.

export interface KindCoverage {
  judged: number;
  covered: number;
  coverage_pct: number | null;
  nominal_pct: number;
  enough: boolean;
}
export type CoverageReport = Readonly<Record<string, KindCoverage>>;

export const REPORT_GAP_MS = 6 * 86_400_000;
export const OFF_BY_POINTS = 15;
const KIND_AR: Readonly<Record<string, string>> = {
  weekly_spend: "صرف الأسبوع",
  runs_out: "هيخلص",
  month_spend: "صرف الشهر",
  side_money: "الفلوس الجانبية",
};

export function verdict(
  c: KindCoverage,
): "not_enough" | "ok" | "too_narrow" | "too_wide" {
  if (!c.enough || c.coverage_pct === null) return "not_enough";
  const gap = c.coverage_pct - c.nominal_pct;
  if (gap < -OFF_BY_POINTS) return "too_narrow";
  if (gap > OFF_BY_POINTS) return "too_wide";
  return "ok";
}

const LINE: Readonly<
  Record<ReturnType<typeof verdict>, (k: string, c: KindCoverage) => string>
> = {
  not_enough: (k, c) =>
    `• ${k}: ${c.judged} حكم بس، لسه مبدّري نقيس (محتاج ٥ على الأقل)`,
  ok: (k, c) =>
    `• ${k}: ${c.coverage_pct}٪ (الاسمي ${c.nominal_pct}٪) من ${c.judged} حكم، سليم`,
  too_narrow: (k, c) =>
    `• ${k}: ${c.coverage_pct}٪ بس (الاسمي ${c.nominal_pct}٪) من ${c.judged} حكم، النطاق ضيق`,
  too_wide: (k, c) =>
    `• ${k}: ${c.coverage_pct}٪ (الاسمي ${c.nominal_pct}٪) من ${c.judged} حكم، النطاق واسع`,
};

export interface ReportDecision {
  send: boolean;
  message: string;
  reason: "sent_recently" | "no_data" | "ok";
}

/** يتبعت مرة كل ٦ أيام، ولو مفيش ولا توقع اتحكم عليه مايتبعتش حاجة. */
export function decideForecastReport(
  coverage: CoverageReport | null | undefined,
  now: Date,
  lastSentAt: Date | null,
): ReportDecision {
  if (lastSentAt && now.getTime() - lastSentAt.getTime() < REPORT_GAP_MS) {
    return { send: false, message: "", reason: "sent_recently" };
  }
  const kinds = Object.entries(coverage ?? {}).filter(([, c]) =>
    c && c.judged > 0
  );
  if (!kinds.length) return { send: false, message: "", reason: "no_data" };
  const lines = kinds.map(([k, c]) => LINE[verdict(c)](KIND_AR[k] ?? k, c));
  return {
    send: true,
    message: `📊 تغطية نطاق التوقعات (آخر ٩٠ يوم)\n\n${lines.join("\n")}`,
    reason: "ok",
  };
}
