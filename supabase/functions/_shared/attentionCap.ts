// 4.2 slice A: one daily attention cap per person across every proactive channel.
// On by default (M2.2, calm by default); ZAD_ATTENTION_CAP=0 turns it off. The gate is the SQL function zad_attention_take (cap 6 per local day).
// A failed call lets the send through: a broken gate must never silence a person.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";

export const attentionCapEnabled = (): boolean => Deno.env.get("ZAD_ATTENTION_CAP") !== "0";

export type AttentionPriority = "low" | "normal" | "high";
export type AttentionOpts = { priority?: AttentionPriority; title?: string; topic?: string };

/** Moment name to priority (+ digest topic). Bills, dues and appointments are high; offers and tips low; unknown normal. */
export function attentionMeta(moment?: string | null): { priority: AttentionPriority; topic?: string } {
  const m = (moment ?? "").toLowerCase();
  if (/bill|due|install|obligation|appointment|rent|dose/.test(m)) return { priority: "high" };
  if (/offer|deal|promo|coupon/.test(m)) return { priority: "low", topic: "عروض" };
  if (/tip|suggest/.test(m)) return { priority: "low" };
  return { priority: "normal" };
}

/**
 * true = go ahead and send. Always true when the flag is off (no call is made).
 * The last 2 of the 6 daily slots are kept for priority "high". A refusal with a title is kept for the evening digest.
 */
export async function attentionTake(
  sb: Pick<SupabaseClient, "rpc">, userId: string, channel: string, critical = false, opts: AttentionOpts = {},
): Promise<boolean> {
  if (!attentionCapEnabled()) return true;
  try {
    const { data, error } = await sb.rpc("zad_attention_take", {
      p_user: userId, p_channel: channel, p_critical: critical,
      p_priority: opts.priority ?? "normal", p_title: opts.title ?? null, p_topic: opts.topic ?? null,
    });
    if (error) throw error;
    return data !== false;
  } catch (e) {
    console.warn("[attention_cap] gate failed, letting it through:", (e as Error)?.message);
    return true;
  }
}

/** Acceptance metric: share of that UTC day's items nobody saw (insight seen_at null, notification is_read false). Target < 0.10. */
export async function attentionUnseenRatio(
  sb: Pick<SupabaseClient, "from">, day: string,
): Promise<{ shown: number; unseen: number; ratio: number | null }> {
  const from = `${day}T00:00:00Z`;
  const to = new Date(Date.parse(from) + 86_400_000).toISOString();
  const [ins, notes] = await Promise.all([
    sb.from("zad_insights").select("seen_at").gte("created_at", from).lt("created_at", to),
    sb.from("app_notifications").select("is_read").gte("created_at", from).lt("created_at", to),
  ]);
  const a = (ins.data ?? []) as { seen_at: string | null }[];
  const b = (notes.data ?? []) as { is_read: boolean | null }[];
  const shown = a.length + b.length;
  const unseen = a.filter((r) => !r.seen_at).length + b.filter((r) => !r.is_read).length;
  return { shown, unseen, ratio: shown ? unseen / shown : null };
}
