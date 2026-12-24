// م٥.٧: تنبيه المالك لما مهمة طابور تفشل، أو مفتاح وقف يقفل، أو كرون يتأخر (وحدة نقية، بنفس نمط flyerHealthAlert.ts).
// المدخل: خرج zad_diag_cron_health (الكرونات)، وصفوف مهام الطابور الفاشلة، ومفاتيح الوقف. الإرسال في zad-telegram-bot ?job=ops_alert.

export type CronJobRow = {
  jobname: string; schedule?: string | null; active?: boolean | null;
  failed_24h?: number | null; recent?: { status?: string; at?: string }[] | null;
};
export type FailedQueueJob = { queue: string; id?: string | number | null; attempts?: number | null; error?: string | null };
export type KillSwitch = { name: string; tripped: boolean; reason?: string | null; since?: string | null };
/** صف zad_kill_switches (م٥.٤): enabled=false يعني واقف. */
export type KillSwitchRow = { key: string; enabled: boolean; reason?: string | null; updated_at?: string | null };

/** صفوف جدول مفاتيح الوقف ⇒ مدخل التنبيه. المفتاح المقفول (enabled=false) بس هو اللي بيتحول. */
export function killSwitchesFromRows(rows: KillSwitchRow[] | null | undefined): KillSwitch[] {
  return (rows ?? []).map((r) => ({ name: r.key, tripped: r.enabled === false, reason: r.reason ?? null, since: r.updated_at ?? null }));
}

/** A row of zad_admin_alert_log. kind 'job_lost:<job>:<part>' is a run that lost accounts (zad-brain dailyBrain.ts trackedRun). */
export type AlertLogRow = { kind: string; last_sent: string; state?: string | null };
/** zad_diag_http_calls: what our own functions answered the database in the last 6 hours. */
export type HttpCalls = { total?: number; failed?: number; sample?: string | null };
/** zad_google_budget_status. */
export type BudgetStatus = { period_start?: string; buckets?: Record<string, { cap_usd: number; spent_usd: number }> };
/** The thresholds (50/80/100) already reported this month; kept as zad_admin_alert_log.state of 'budget_alert'. */
export type BudgetSent = { period?: string; sent?: Record<string, number> };

/** A run still working is not a lost one: a worker lives 150 seconds. */
const RUN_LIFE_MS = 5 * 60_000;
const JOB_NAMES: Record<string, string> = { nightly: "تعلّم الليل", daily: "تحليل الصبح" };
const BUDGET_NAMES: Record<string, string> = {
  google_llm_emergency: "الشات الذكي", google_maps_paid: "الخرايط", google_tts_paid: "الصوت", google_pharmacy_paid: "الصيدلية",
};

export type OpsAlertDecision = {
  alert: boolean; message: string; reason: string; issues: string[];
  /** Store after the message is sent, so each threshold is told once a month. */
  budgetSent?: BudgetSent;
};

const MIN = 60_000;
export const ALERT_GAP_MS = 6 * 3600_000;
/** الكرون متأخر لو آخر تشغيل أقدم من ٣ أضعاف الفترة (وبحد أدنى ١٥ دقيقة). */
export const DELAY_FACTOR = 3;

/** الفترة المتوقعة بالمللي ثانية من تعبير cron بسيط؛ null لو الشكل مش مفهوم (ماننبّهش على اللي مانعرفوش). */
export function expectedIntervalMs(schedule: string | null | undefined): number | null {
  const f = (schedule ?? "").trim().split(/\s+/);
  if (f.length !== 5) return null;
  const [min, hour, dom, mon, dow] = f;
  if (min === "*" && hour === "*" && dom === "*" && mon === "*" && dow === "*") return MIN;
  const step = /^\*\/(\d{1,2})$/.exec(min);
  if (step && hour === "*" && dom === "*" && mon === "*" && dow === "*") return Number(step[1]) * MIN || null;
  if (/^\d{1,2}$/.test(min) && hour === "*" && dom === "*" && mon === "*" && dow === "*") return 60 * MIN;
  if (/^\d{1,2}(-\d{1,2})?$/.test(min) && /^\d{1,2}$/.test(hour) && dom === "*" && mon === "*") {
    return dow === "*" ? 24 * 60 * MIN : 7 * 24 * 60 * MIN;
  }
  return null;
}

const clip = (s: unknown, n: number) => String(s ?? "").replace(/\s+/g, " ").slice(0, n);

function stoppedFor(since: string | null | undefined, nowMs: number): string {
  const t = since ? Date.parse(since) : NaN;
  if (Number.isNaN(t) || nowMs < t) return "";
  const m = Math.floor((nowMs - t) / MIN);
  if (m < 60) return ` من ${m} دقيقة`;
  const h = Math.floor(m / 60);
  return h < 48 ? ` من ${h} ساعة` : ` من ${Math.floor(h / 24)} يوم`;
}

export function decideOpsAlert(input: {
  crons?: CronJobRow[]; queueFailures?: FailedQueueJob[]; killSwitches?: KillSwitch[];
  /** آخر عطل صوت في تليجرام (zad_admin_alert_log kind='voice_fallback'): via=azure اتنقذ، free_down الصوت المجاني رافض
   *  (why = سببه)، وأي حاجة تانية Gemini وقع والفويس اتفقد. */
  voiceFallback?: { at: string; via?: string; why?: string } | null;
  alertLog?: AlertLogRow[];
  http?: HttpCalls | null;
  budget?: BudgetStatus | null;
  budgetSent?: BudgetSent | null;
  /** The cron check itself did not answer. */
  healthError?: string | null;
  now: Date; lastAlertAt?: Date | null;
}): OpsAlertDecision {
  const nowMs = input.now.getTime();
  const issues: string[] = [];
  const kinds = new Set<string>();

  if (input.healthError) {
    kinds.add("check_failed");
    issues.push(`فحص الكرونات نفسه وقع: ${clip(input.healthError, 80)}`);
  }
  const lost = new Map<string, { lost: number; started: number }>();
  for (const row of input.alertLog ?? []) {
    const age = nowMs - Date.parse(row.last_sent);
    if (!row.kind.startsWith("job_lost:") || !(age >= RUN_LIFE_MS && age <= ALERT_GAP_MS + RUN_LIFE_MS)) continue;
    let run: { started?: number; failed?: number } = {};
    try { run = JSON.parse(row.state ?? "{}"); } catch { /* counted as lost with no number */ }
    const job = row.kind.split(":")[1];
    const sum = lost.get(job) ?? { lost: 0, started: 0 };
    sum.started += run.started ?? 0;
    sum.lost += run.failed ?? run.started ?? 0; // no result: the worker was stopped half way
    lost.set(job, sum);
  }
  for (const [job, n] of lost) {
    kinds.add("job_lost");
    issues.push(`${JOB_NAMES[job] ?? clip(job, 40)} ماكملش: لحد ${n.lost} حساب من ${n.started} في الدفعات اللي وقعت`);
  }
  if ((input.http?.failed ?? 0) > 0) {
    kinds.add("http_failed");
    issues.push(`نداءات مجدولة وقعت: ${input.http!.failed} من ${input.http!.total ?? "?"} في آخر ٦ ساعات (${clip(input.http!.sample, 80)})`);
  }
  const period = input.budget?.period_start ?? "";
  const told = input.budgetSent?.period === period ? { ...input.budgetSent.sent } : {};
  let budgetSent: BudgetSent | undefined;
  for (const [bucket, b] of Object.entries(input.budget?.buckets ?? {})) {
    if (!(b.cap_usd > 0)) continue;
    // A call is refused when it would pass the cap, so the last cent is never spent: 99% is «100%».
    const level = b.spent_usd >= b.cap_usd * 0.99 ? 100 : b.spent_usd >= b.cap_usd * 0.8 ? 80 : b.spent_usd >= b.cap_usd * 0.5 ? 50 : 0;
    if (level <= (told[bucket] ?? 0)) continue;
    told[bucket] = level;
    budgetSent = { period, sent: told };
    kinds.add("budget");
    const word = level === 100 ? "خلص" : level === 80 ? "قرب يخلص" : "عدّى النص";
    issues.push(`رصيد جوجل ${word}: ${BUDGET_NAMES[bucket] ?? clip(bucket, 40)} (${b.spent_usd.toFixed(2)} من ${b.cap_usd.toFixed(2)} دولار)`);
  }
  for (const q of input.queueFailures ?? []) {
    kinds.add("queue_failed");
    issues.push(`مهمة فشلت في الطابور ${clip(q.queue, 40)}${q.id != null ? ` (#${clip(q.id, 20)})` : ""}${q.attempts ? ` بعد ${q.attempts} محاولة` : ""}${q.error ? `: ${clip(q.error, 80)}` : ""}`);
  }
  for (const k of input.killSwitches ?? []) {
    if (!k.tripped) continue;
    kinds.add("kill_switch");
    const what = k.name === "pause_all" ? "كل المهام واقفة (pause_all)"
      : k.name.startsWith("job:") ? `المهمة ${clip(k.name.slice(4), 40)} واقفة (${clip(k.name, 40)})`
      : `مفتاح وقف اتقفل: ${clip(k.name, 40)}`;
    issues.push(`${what}${stoppedFor(k.since, nowMs)}${k.reason ? ` (${clip(k.reason, 80)})` : ""}`);
  }
  const vf = input.voiceFallback;
  const vfAt = vf?.at ? Date.parse(vf.at) : NaN;
  if (vf && !Number.isNaN(vfAt) && nowMs - vfAt <= ALERT_GAP_MS && nowMs >= vfAt) {
    kinds.add("voice_fallback");
    issues.push(vf.via === "azure"
      ? "صوت Gemini وقع في تليجرام، والفويس اتبعت من Azure"
      : vf.via === "free_down"
      ? `الصوت المجاني (Groq) مش شغال (${clip(vf.why, 60)})، فالحسابات المجانية بيوصلها نص من غير صوت.` +
        (vf.why === "model_terms_required" ? " الحل: افتح console.groq.com ووافق على شروط موديل الصوت orpheus-arabic-saudi" : "")
      : "صوت Gemini وقع في تليجرام ومفيش احتياطي اشتغل، الفويس اتبعت نص بس");
  }
  for (const c of input.crons ?? []) {
    if (c.active === false) continue;
    const last = c.recent?.[0];
    const lastMs = last?.at ? Date.parse(last.at) : NaN;
    if (last?.status === "failed" && (c.failed_24h ?? 0) > 0) {
      kinds.add("cron_failed");
      issues.push(`كرون فشل: ${clip(c.jobname, 50)} (${c.failed_24h} مرة في ٢٤ ساعة)`);
      continue;
    }
    const every = expectedIntervalMs(c.schedule);
    if (every !== null && !Number.isNaN(lastMs)) {
      const limit = Math.max(every * DELAY_FACTOR, 15 * MIN);
      if (nowMs - lastMs > limit) {
        kinds.add("cron_delayed");
        issues.push(`كرون متأخر: ${clip(c.jobname, 50)} (آخر تشغيل من ${Math.round((nowMs - lastMs) / MIN)} دقيقة)`);
      }
    }
  }

  if (issues.length === 0) return { alert: false, message: "", reason: "healthy", issues };
  if (input.lastAlertAt && nowMs - input.lastAlertAt.getTime() < ALERT_GAP_MS) {
    return { alert: false, message: "", reason: "cooldown", issues };
  }
  // Budget lines first: a line cut from the message would still be marked as told.
  const shown = [...issues].sort((a, b) => Number(b.startsWith("رصيد جوجل")) - Number(a.startsWith("رصيد جوجل"))).slice(0, 8);
  const lines = ["تنبيه: في أعطال محتاجة نظرة.", ...shown.map((i) => `- ${i}`)];
  if (issues.length > shown.length) lines.push(`وفي ${issues.length - shown.length} تانيين.`);
  return { alert: true, message: lines.join("\n"), reason: [...kinds].sort().join("+"), issues, budgetSent };
}
