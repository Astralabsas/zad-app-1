// One send per (job, person, ref, day), for scheduled jobs that have no log of their own (20261234080000).
// A job cut into parts may run one part twice; the claim is what keeps the second run quiet.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";

const CONFLICT = "job,user_id,ref,day";

/** True when this run is the one that sends. A failed claim sends: a repeat is the old behaviour, silence is not. */
export async function claimSend(
  sb: Pick<SupabaseClient, "from">, job: string, userId: string, ref: string, day: string,
): Promise<boolean> {
  const { data, error } = await sb.from("zad_job_sends")
    .upsert({ job, user_id: userId, ref, day }, { onConflict: CONFLICT, ignoreDuplicates: true })
    .select("job");
  if (error) {
    console.error(`[job_sends] claim failed for ${job}:`, error.message);
    return true;
  }
  return !!data?.length;
}

/**
 * Tells the cron that the deployed function reads `part`: until this row exists the migration only lets part 0 run,
 * so the old code (which handles everyone on every call) is not called twenty times.
 */
export async function markPartsReady(sb: Pick<SupabaseClient, "from">, job: string): Promise<void> {
  const { error } = await sb.from("zad_job_sends")
    .upsert({ job: "ready", user_id: null, ref: job, day: "1970-01-01" }, { onConflict: CONFLICT, ignoreDuplicates: true });
  if (error) console.error(`[job_sends] ready mark failed for ${job}:`, error.message);
}
