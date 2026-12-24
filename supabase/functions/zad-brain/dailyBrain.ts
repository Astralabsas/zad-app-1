// التحليل اليومي للعقل — مين بيصحّيه.
//
// مسار trigger="daily" في zad-brain موجود من زمان (تحليل كامل للـsnapshot، رؤى، أسئلة،
// وحارس ١٢ ساعة ضد التكرار) بس مفيش كرون كان بيناديه: تقرير الصحة بعد نشر ٢٠٢٦-٠٩-٢٧
// قال إن آخر ٧٢ ساعة فيها brain_runs = «chat|success: 1» بس — ولا تشغيلة daily واحدة.
// الكرون (brain-daily-analysis) بينادي run_daily_brain مرة الصبح، وده بيشغّل التحليل لكل
// حساب كطلب منفصل لنفس الفانكشن بمفتاح الخدمة — كل حساب في تشغيلة لوحده، فحساب بطيء أو
// واقع مابيوقفش الباقيين، ومفيش تشغيلة واحدة بتقرب من حد وقت الفانكشن.

import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { allPages } from "../_shared/allPages.ts";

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
 * The daily jobs run once a minute for an hour, each run taking its own accounts (migration 20261234030000). One run for
 * everybody lost people: Supabase refuses the 31st function-to-function call of a chain inside a minute, and stops a
 * worker after 150 seconds. Each cron run is its own chain, paced by [callPacer].
 * shortcut: good for 2,500 accounts at night and 1,500 active in the morning. Past that, or when the alarm says a run
 * lost accounts, more runs.
 */
export const DAILY_PARTS = 10; // runs of a body that names no `parts` (the schedule before 20261234030000)

/** Calls one run may make in [WINDOW_MS]: under the platform's 30. */
export const CALLS_PER_WINDOW = 28;
export const WINDOW_MS = 61_000;
/** Calls a morning run plans for: two windows, so it ends inside 150 s. */
export const RUN_CALLS = 56;
/** Web searches one account's research can make (staff.ts researchStaples). */
export const RESEARCH_CALLS = 3;

/** FNV-1a: an account keeps its run even when the list grows between two runs of the same hour. */
function hashOf(id: string): number {
  let h = 2166136261;
  for (let i = 0; i < id.length; i++) h = Math.imul(h ^ id.charCodeAt(i), 16777619);
  return h >>> 0;
}

/** The accounts of run number [part] of [parts]; every account when the call names no part (a run by hand). */
export function accountsOfPart(ids: string[], part: unknown, parts?: unknown): string[] {
  const sorted = [...ids].sort();
  if (typeof part !== "number") return sorted;
  return typeof parts === "number"
    ? sorted.filter((id) => hashOf(id) % parts === part)
    : sorted.filter((_, i) => i % DAILY_PARTS === part);
}

/** Which run of a cron a call is. Without `part` the call handles everyone. */
export interface RunPart { part?: unknown; parts?: unknown }

/** The accounts active in the last 7 days (every page of them) that fall in this run. */
export async function activeAccountsOfPart(sb: SupabaseClient, run: RunPart = {}): Promise<string[]> {
  const { data, error } = await allPages<string | { zad_active_user_ids?: string }>((from, to) =>
    sb.rpc("zad_active_user_ids", { p_days: 7 }).range(from, to)
  );
  if (error) console.error("zad_active_user_ids failed:", error.message);
  const ids = (data ?? []).map((r) => typeof r === "string" ? r : String(r?.zad_active_user_ids ?? "")).filter(Boolean);
  return accountsOfPart(ids, run.part, run.parts);
}

/**
 * The accounts of one morning run that may research today. Research costs [RESEARCH_CALLS] calls, so only as many as the
 * run can afford, and the turn moves every day. Everybody still gets their cards.
 */
export function researchTurns(ids: string[], day: number): Set<string> {
  const turns = Math.max(0, Math.min(ids.length, Math.floor((RUN_CALLS - ids.length) / RESEARCH_CALLS)));
  return new Set(Array.from({ length: turns }, (_, i) => ids[(day * turns + i) % ids.length]));
}

/** `await pace(n)` returns when n more calls fit: no more than [CALLS_PER_WINDOW] in any [WINDOW_MS]. */
export function callPacer(
  now: () => number = Date.now,
  sleep: (ms: number) => Promise<unknown> = (ms) => new Promise((r) => setTimeout(r, ms)),
): (calls?: number) => Promise<void> {
  const spent: number[] = [];
  let queue = Promise.resolve();
  return (calls = 1) =>
    queue = queue.then(async () => {
      while (true) {
        while (spent.length && now() - spent[0] >= WINDOW_MS) spent.shift();
        if (spent.length + calls <= CALLS_PER_WINDOW) break;
        await sleep(spent[0] + WINDOW_MS - now());
      }
      for (let i = 0; i < calls; i++) spent.push(now());
    });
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
