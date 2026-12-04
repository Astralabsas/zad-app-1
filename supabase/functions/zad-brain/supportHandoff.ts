// المحادثة الحية مع موظف دعم (20261206100000) من ناحية العقل: فتحها من الأداة، والسكوت طول ما هي مفتوحة.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";

export const SUPPORT_RELAYED_REPLY = "رسالتك وصلت لموظف الدعم، وهيرد عليك هنا.";

/** رسالة من صفحة الدعم والمحادثة مفتوحة ⇒ للموظف، من غير موديل. null = مفيش محادثة، كمّل عادي. */
export async function relaySupportTurn(sb: SupabaseClient, userId: string, surface: unknown, message: string): Promise<string | null> {
  if (surface !== "support" || !message.trim()) return null;
  const { data, error } = await sb.rpc("zad_support_say", { p_user: userId, p_text: message, p_via: "app", p_key: null });
  if (error) console.error("[support] say failed:", error.message);
  return (data as { ok?: boolean } | null)?.ok ? SUPPORT_RELAYED_REPLY : null;
}

/** open_support_ticket بـlive=true: بيرجع كلام للموديل. */
export async function openLiveSupport(sb: SupabaseClient, userId: string, source: string, message: string): Promise<string> {
  const channel = source === "telegram" ? "telegram" : "app";
  const { data, error } = await sb.rpc("zad_support_open_live", { p_user: userId, p_channel: channel, p_text: message });
  if (error || !(data as { ok?: boolean } | null)?.ok) {
    return `مرفوض: التحويل لموظف ماتمش (${error?.message ?? "?"}) — قول للعميل يجرب زرار «كلّم موظف دعم».`;
  }
  return channel === "telegram"
    ? "اتحول لموظف دعم: رسايله الجاية هنا هتروح للموظف وإنت مش هترد لحد ما المحادثة تتقفل. قوله كده، وإن /end بيرجعه ليك."
    : "اتحول لموظف دعم. قوله يكمل الكلام من صفحة «المساعدة والدعم»، والموظف هيرد عليه هناك.";
}
