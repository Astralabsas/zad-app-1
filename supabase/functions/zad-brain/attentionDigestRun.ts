// 4.2 slice C: one evening line with what the daily cap held back. Cron hourly; per user it sends once a day
// (the SQL claim), from 20:00 local, never in quiet hours. The digest itself is not counted against the cap.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { allPages } from "../_shared/allPages.ts";
import { attentionCapEnabled } from "../_shared/attentionCap.ts";
import { digestLine, type HeldItem } from "../_shared/attentionDigest.ts";
import { accountsOfPart, type RunPart } from "./dailyBrain.ts";
import { isQuietHourIn, localHourIn, quietWindowOf } from "./shared.ts";

export const DIGEST_FROM_HOUR = 20;
export type DigestSender = (userId: string, title: string, body: string) => Promise<unknown>;
export interface DigestSummary { checked: number; sent: number; skipped: number }

export async function runAttentionDigest(
  sb: Pick<SupabaseClient, "from" | "rpc">, send: DigestSender, nowMs = Date.now(), run: RunPart = {},
): Promise<DigestSummary> {
  const out: DigestSummary = { checked: 0, sent: 0, skipped: 0 };
  if (!attentionCapEnabled()) return out;
  const since = new Date(nowMs - 36 * 3_600_000).toISOString();
  const { data: held } = await allPages<{ user_id: string }>((from, to) =>
    sb.from("zad_attention_sends").select("user_id").eq("held", true).gte("sent_at", since).order("id").range(from, to)
  );
  const ids = accountsOfPart([...new Set((held ?? []).map((r) => r.user_id))], run.part, run.parts);
  const users: { id: string; country?: string | null; timezone?: string | null; sleep_bed?: string | null; sleep_wake?: string | null }[] = [];
  // By 200 ids: a longer list makes the request's address too long.
  for (let i = 0; i < ids.length; i += 200) {
    const { data } = await sb.from("zad_users").select("id,country,timezone,sleep_bed,sleep_wake").in("id", ids.slice(i, i + 200));
    users.push(...(data ?? []) as typeof users);
  }
  for (const u of users) {
    out.checked++;
    try {
      let tz = u.timezone || "";
      if (!tz) tz = String((await sb.rpc("zad_market_timezone", { p_country: u.country ?? null })).data ?? "") || "Africa/Cairo";
      const hour = localHourIn(tz, nowMs);
      if (hour < DIGEST_FROM_HOUR || isQuietHourIn(hour, quietWindowOf(u.sleep_bed, u.sleep_wake))) { out.skipped++; continue; }
      const { data: items, error } = await sb.rpc("zad_attention_digest_claim", { p_user: u.id });
      if (error) throw error;
      const line = digestLine(((items ?? []) as { title: string; topic: string | null }[])
        .map((r): HeldItem => ({ title: r.title, topic: r.topic ?? undefined })));
      if (!line) { out.skipped++; continue; }
      await send(u.id, "زاد", line);
      out.sent++;
    } catch (e) {
      console.warn("[attention_digest] user failed:", (e as Error)?.message);
      out.skipped++;
    }
  }
  return out;
}
