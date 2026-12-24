// المكان الوحيد اللي ربط الحساب بيتحوّل فيه لشات بنبعتله. ربط قديم على جروب أو على شات الأدمن = كأنه مش مربوط.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { allPages } from "../_shared/allPages.ts";
import { isCustomerChatId } from "../_shared/telegramChat.ts";
import { accountsOfPart, type RunPart } from "../zad-brain/dailyBrain.ts";

/** Reverse of resolveUserId — the push jobs only know user_id (from a DB trigger row), never chat_id.
 * Returns null for an unbound user, which the caller treats as a silent no-op. */
export async function resolveChatId(sb: SupabaseClient, userId: string): Promise<number | null> {
  const { data, error } = await sb.from("telegram_bindings")
    .select("chat_id")
    .eq("user_id", userId)
    .not("bound_at", "is", null)
    .maybeSingle();
  if (error) throw new Error(`telegram binding lookup failed (${error.code ?? "unknown"})`);
  const chatId = (data as { chat_id: number } | null)?.chat_id ?? null;
  return isCustomerChatId(chatId) ? chatId : null;
}

/** كل الحسابات المربوطة بشات خاص — لجوبات الكرون اللي بتلف على الكل. */
export async function listBoundChats(sb: SupabaseClient, run: RunPart = {}): Promise<Array<{ user_id: string; chat_id: number }>> {
  const { data } = await allPages<{ user_id: string; chat_id: number }>((from, to) =>
    sb.from("telegram_bindings")
      .select("user_id,chat_id")
      .not("bound_at", "is", null)
      .not("chat_id", "is", null)
      .order("id")
      .range(from, to)
  );
  const mine = new Set(accountsOfPart((data ?? []).map((b) => b.user_id), run.part, run.parts));
  return (data ?? []).filter((b) => mine.has(b.user_id) && isCustomerChatId(b.chat_id));
}
