// التحليل اليومي للعقل — مين بيصحّيه.
//
// مسار trigger="daily" في zad-brain موجود من زمان (تحليل كامل للـsnapshot، رؤى، أسئلة،
// وحارس ١٢ ساعة ضد التكرار) بس مفيش كرون كان بيناديه: تقرير الصحة بعد نشر ٢٠٢٦-٠٩-٢٧
// قال إن آخر ٧٢ ساعة فيها brain_runs = «chat|success: 1» بس — ولا تشغيلة daily واحدة.
// الكرون (brain-daily-analysis) بينادي run_daily_brain مرة الصبح، وده بيشغّل التحليل لكل
// حساب كطلب منفصل لنفس الفانكشن بمفتاح الخدمة — كل حساب في تشغيلة لوحده، فحساب بطيء أو
// واقع مابيوقفش الباقيين، ومفيش تشغيلة واحدة بتقرب من حد وقت الفانكشن.

/** بيشغّل [invoke] لكل حساب، [batchSize] في نفس الوقت، ويرجّع العدّ. مابيرميش أبداً. */
export async function runDailyForUsers(
  userIds: string[],
  invoke: (userId: string) => Promise<boolean>,
  batchSize = 3,
): Promise<{ started: number; ok: number; failed: number }> {
  const ids = [...new Set(userIds.filter((u) => typeof u === "string" && u.trim()))];
  let ok = 0;
  let failed = 0;
  for (let i = 0; i < ids.length; i += Math.max(1, batchSize)) {
    const batch = ids.slice(i, i + Math.max(1, batchSize));
    const results = await Promise.allSettled(batch.map((u) => invoke(u)));
    for (const r of results) {
      if (r.status === "fulfilled" && r.value) ok++;
      else failed++;
    }
  }
  return { started: ids.length, ok, failed };
}

/**
 * The jobs above run once a minute for ten minutes, each run taking a tenth of the accounts (migration
 * 20261233900000). One run for everybody lost people: Supabase refuses the 31st function-to-function call of a chain
 * inside a minute (the night did 30 accounts of 82), and stops a worker after 150 seconds (the morning did 24 of 35).
 * shortcut: good for about 150 active accounts and 300 in total, more runs when the alarm says a run lost accounts.
 */
export const DAILY_PARTS = 10;

/** The accounts of run number [part]; every account when the call names no part (a run by hand). */
export function accountsOfPart(ids: string[], part: unknown): string[] {
  const sorted = [...ids].sort();
  return typeof part === "number" ? sorted.filter((_, i) => i % DAILY_PARTS === part) : sorted;
}

type AlertRows = {
  upsert(row: { kind: string; last_sent: string; state: string }): PromiseLike<{ error: { message: string } | null }>;
  delete(): { eq(column: string, value: string): PromiseLike<{ error: { message: string } | null }> };
};

/**
 * Runs [work] for [started] accounts and leaves a row for the owner's alarm (zad-telegram-bot ?job=ops_alert) unless
 * every account was done. The row is written before the work, so a worker stopped half way leaves it behind too.
 */
export async function trackedRun(
  rows: () => AlertRows,
  job: string,
  started: number,
  work: () => Promise<{ started: number; ok: number; failed: number }>,
): Promise<void> {
  const kind = `job_lost:${job}`;
  const note = async (state: Record<string, number>) => {
    const { error } = await rows().upsert({ kind, last_sent: new Date().toISOString(), state: JSON.stringify(state) });
    if (error) console.error(`[${job}] alarm row failed:`, error.message);
  };
  if (started > 0) await note({ started });
  const r = await work();
  console.log(`[${job}] started=${r.started} ok=${r.ok} failed=${r.failed}`);
  if (r.failed > 0) await note(r);
  else await rows().delete().eq("kind", kind);
}
