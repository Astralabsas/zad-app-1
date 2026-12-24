// زاد بيسأل (zad_insights kind='question') والرد بييجي رسالة عادية. البوت وشات التطبيق بيلزقوا السؤال بنفس القواعد.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";

export type OpenQuestion = {
  id: string; title: string; body: string; about_item: string | null; created_at: string;
  dedupe_key: string | null; action_type: string | null;
};

/** كام رسالة يتلزق فيهم السؤال المعلّق بالكتير. */
export const PENDING_QUESTION_MAX_TURNS = 3;
export const QUESTION_HEADER = "=== سؤال معلّق من زاد، اتبعت للعميل خلال آخر ٢٤ ساعة ===";

export async function latestOpenQuestion(sb: SupabaseClient, userId: string): Promise<OpenQuestion | null> {
  const { data } = await sb.from("zad_insights")
    .select("id,title,body,about_item,created_at,dedupe_key,action_type")
    .eq("user_id", userId)
    .eq("kind", "question")
    .eq("status", "pending")
    .gte("created_at", new Date(Date.now() - 24 * 60 * 60 * 1000).toISOString())
    .order("created_at", { ascending: false })
    .limit(1)
    .maybeSingle();
  return (data as OpenQuestion | null) ?? null;
}

/** السؤال اللي لسه يتلزق. سؤال اتبعت مع ٣ رسايل ومااتردش عليه بيتعلّم seen (الكارت بيفضل في التطبيق). */
export async function loadOpenQuestion(sb: SupabaseClient, userId: string): Promise<OpenQuestion | null> {
  const q = await latestOpenQuestion(sb, userId);
  if (!q) return null;
  const { count } = await sb.from("zad_chat_turns").select("id", { count: "exact", head: true })
    .eq("user_id", userId).eq("role", "user").gte("created_at", q.created_at);
  if ((count ?? 0) < PENDING_QUESTION_MAX_TURNS) return q;
  await sb.from("zad_insights").update({ status: "seen" }).eq("id", q.id).eq("status", "pending");
  return null;
}

/** السؤال سياق مش wrapper: الرسالة ممكن تكون طلب جديد مالوش علاقة. */
export function questionBlock(q: OpenQuestion, text: string): string {
  const about = q.about_item ? ` (بخصوص: ${q.about_item})` : "";
  return `${QUESTION_HEADER}\n` +
    `${q.title} — ${q.body}${about}\n` +
    "=== نهاية السؤال ===\n" +
    "لو الرسالة اللي تحت رد على السؤال ده، فسّرها في سياقه — خصوصاً الأرقام: رقم في " +
    "رد على سؤال عن يوم هو **يوم**، مش مبلغ. لو الرسالة طلب جديد مالوش علاقة، تجاهل " +
    "السؤال ده تماماً.\n\n" +
    text;
}

type Detected = { dedupe_key?: string | null } | null | undefined;

/**
 * الأداة اللي بتحفظ إجابة السؤال ده، أو null. المفاتيح هي اللي السيرفر بيكتبها فعلاً. الدورة والالتزام لازم مفتاح
 * السؤال يطابق المكتشف دلوقتي، وإلا الإجابة هتتكتب على سؤال تاني.
 */
export function questionTool(
  q: OpenQuestion, snap: { cycle_detection?: Detected; obligation_detection?: Detected },
): string | null {
  const key = q.dedupe_key ?? "";
  if (key.startsWith("cash_reconciliation_")) return "reconcile_cash_balance";
  if (key.startsWith("cycle_start_confirm_")) {
    return snap.cycle_detection?.dedupe_key === key ? "confirm_cycle_start" : null;
  }
  if (key.startsWith("obligation_confirm_")) {
    return snap.obligation_detection?.dedupe_key === key ? "confirm_obligation" : null;
  }
  if (key.startsWith("uncategorized_spend_")) return "set_transaction_category";
  if (key.startsWith("notif_ambiguous_")) return "log_transaction";
  return q.about_item && q.action_type === "number" ? "update_inventory_qty" : null;
}

/** هل نجاح النداء ده معناه إن السؤال اتجاوب؟ */
export function answersQuestion(q: OpenQuestion, tool: string, input: unknown, offered: string | null): boolean {
  // log_transaction عامة: مصروف جديد مايتفرقش عن إجابة إشعار البنك، فمابنعلّمش.
  if (tool !== offered || tool === "log_transaction") return false;
  const i = (input ?? {}) as { item_name?: unknown; cycle_start_day?: unknown };
  if (tool === "update_inventory_qty") return String(i.item_name ?? "").trim() === q.about_item?.trim();
  if (tool === "confirm_cycle_start") return q.dedupe_key === `cycle_start_confirm_${i.cycle_start_day}`;
  return true;
}

export async function markQuestionActed(sb: SupabaseClient, userId: string, id: unknown): Promise<void> {
  if (typeof id !== "string" || !id) return;
  await sb.from("zad_insights").update({ status: "acted", updated_at: new Date().toISOString() })
    .eq("id", id).eq("user_id", userId).eq("kind", "question").in("status", ["pending", "seen"]);
}
