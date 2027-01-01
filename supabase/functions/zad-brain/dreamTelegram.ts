// Zado's morning dream on Telegram, for a person who has not opened the app today. The wording is PetStories.dream's (Egyptian;
// inDialect turns it Saudi/Gulf). Real data or nothing: no transactions yesterday, no dream. Once per person per local day:
// «قيل» = a zad_attention_sends row `aware:dream:<local day>` (critical, so the row itself is not counted in the cap; the bot counts the message).
// shortcut: Arabic only (no proactive runner here localizes to en/tr); the four lines are picked without the pet's stage (the server does not keep it).
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { proactiveTurn } from "../_shared/conversationLog.ts";
import { tzOffsetMin } from "../_shared/or/travelCompanion.ts";
import { allPages } from "../_shared/allPages.ts";
import { accountsOfPart, type RunPart } from "./dailyBrain.ts";
import { allowedNow } from "./familyAwareWiring.ts";
import { hourIn } from "./awareWiring.ts";

export const dreamTelegramEnabled = (get: (k: string) => string | undefined = (k) => Deno.env.get(k)): boolean => get("ZAD_DREAM_TELEGRAM") === "1";

const DAY = 86_400_000;
export type DreamTxn = { amount: number | null; is_expense: boolean | null; title: string | null; merchant_name?: string | null; transfer_to?: string | null };

const LINES = [
  (w: string) => `حلمت بالليل إن «${w}» قعد يحكيلي عن امبارح… وفهمت إنك كنت محتاجه`,
  (w: string) => `حلمت إني ماشي في سوق كبير، وكل محل اسمه «${w}» امبارح كان يومه`,
  (w: string) => `حلمت بالليل إن «${w}» بيجري ورايا`,
  (w: string) => `حلمت إني بلعب مع «${w}». هو كان أكبر حاجة امبارح`,
];

/** The biggest real expense of yesterday, told as the pet's dream; null with none. */
export function dreamLine(yesterday: readonly DreamTxn[], rng: () => number = Math.random): string | null {
  const top = yesterday.filter((t) => t.is_expense === true && !t.transfer_to && Number(t.amount) > 0)
    .sort((a, b) => Number(b.amount) - Number(a.amount))[0];
  const what = (top?.merchant_name?.trim() || top?.title?.trim() || "");
  return what ? LINES[Math.floor(rng() * LINES.length)](what) : null;
}

/** Local midnight (UTC ms) of the local day [back] days ago, and the local calendar date of now. */
export function localDay(now: Date, tz: string, back = 0): { startMs: number; date: string } {
  const at = new Date(now.getTime() - back * DAY);
  const date = new Intl.DateTimeFormat("en-CA", { timeZone: tz, year: "numeric", month: "2-digit", day: "2-digit" }).format(at);
  const [y, m, d] = date.split("-").map(Number);
  return { date, startMs: Date.UTC(y, m - 1, d) - tzOffsetMin(at, tz) * 60_000 };
}

/** The gate: 9:00 to 11:59 local, not told today, and the app not opened since local 05:00. */
export function dreamDue(o: { hour: number; toldToday: boolean; lastSeenMs: number | null; fiveMs: number }): boolean {
  return o.hour >= 9 && o.hour < 12 && !o.toldToday && !(o.lastSeenMs !== null && o.lastSeenMs >= o.fiveMs);
}

export type DreamTell = (userId: string, title: string, body: string) => Promise<"delivered" | "not_linked" | "no_secret" | "failed">;
export interface DreamDeps { tell: DreamTell; word: (userId: string, text: string) => Promise<string> }

/** On the wake-suggestions hourly cron. Returns how many people were told. */
export async function runDreamTelegram(sb: SupabaseClient, deps: DreamDeps, now: Date = new Date(), run: RunPart = {}): Promise<number> {
  const { data: bound } = await allPages<{ user_id: string }>((from, to) =>
    sb.from("telegram_bindings").select("user_id").not("bound_at", "is", null).order("id").range(from, to));
  let sent = 0;
  for (const uid of accountsOfPart([...new Set((bound ?? []).map((b) => b.user_id))], run.part, run.parts)) {
    try {
      const { data: u } = await sb.from("zad_users").select("timezone").eq("id", uid).maybeSingle();
      const tz = (u as { timezone?: string | null } | null)?.timezone || "Africa/Cairo";
      const hour = hourIn(tz, now);
      if (hour < 9 || hour >= 12) continue; // cheap exit before any other read
      const today = localDay(now, tz), key = `aware:dream:${today.date}`;
      const [{ data: told }, { data: seen }] = await Promise.all([
        sb.from("zad_attention_sends").select("channel").eq("user_id", uid).eq("channel", key).limit(1),
        sb.from("family_members").select("last_seen_at").eq("user_id", uid).order("last_seen_at", { ascending: false, nullsFirst: false }).limit(1),
      ]);
      const seenAt = (seen as { last_seen_at: string | null }[] | null)?.[0]?.last_seen_at;
      if (!dreamDue({
        hour, toldToday: (told ?? []).length > 0, lastSeenMs: seenAt ? Date.parse(seenAt) : null, fiveMs: today.startMs + 5 * 3_600_000,
      }) || !(await allowedNow(sb, uid, now))) continue;
      const { data: tx } = await sb.from("zad_transactions").select("amount,is_expense,title,merchant_name,transfer_to").eq("user_id", uid)
        .gte("created_at", new Date(localDay(now, tz, 1).startMs).toISOString()).lt("created_at", new Date(today.startMs).toISOString()).limit(500);
      const line = dreamLine((tx ?? []) as DreamTxn[]);
      if (!line) continue;
      const text = await deps.word(uid, line);
      if ((await deps.tell(uid, "زادو", text)) !== "delivered") continue;
      await sb.from("zad_chat_turns").insert({ user_id: uid, role: "assistant", text: proactiveTurn("", text) });
      await sb.from("zad_attention_sends").insert({ user_id: uid, channel: key, critical: true });
      sent++;
    } catch (e) {
      console.error("[dream_telegram] person failed:", (e as Error).message);
    }
  }
  return sent;
}
