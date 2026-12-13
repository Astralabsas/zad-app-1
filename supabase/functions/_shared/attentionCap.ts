// 4.2 slice A: one daily attention cap per person across every proactive channel.
// Off unless ZAD_ATTENTION_CAP=1. The gate is the SQL function zad_attention_take (cap 6 per local day).
// A failed call lets the send through: a broken gate must never silence a person.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";

export const attentionCapEnabled = (): boolean => Deno.env.get("ZAD_ATTENTION_CAP") === "1";

/** true = go ahead and send. Always true when the flag is off (no call is made). */
export async function attentionTake(
  sb: Pick<SupabaseClient, "rpc">, userId: string, channel: string, critical = false,
): Promise<boolean> {
  if (!attentionCapEnabled()) return true;
  try {
    const { data, error } = await sb.rpc("zad_attention_take", { p_user: userId, p_channel: channel, p_critical: critical });
    if (error) throw error;
    return data !== false;
  } catch (e) {
    console.warn("[attention_cap] gate failed, letting it through:", (e as Error)?.message);
    return true;
  }
}
