/**
 * One approval card, one state, whichever screen shows it (plan step 4, third row).
 *
 * The app's card used to live only on the phone. Now, when a turn for the app ends on cards,
 * each card is saved in telegram_pending_tools (channel 'app', no chat), the same row Telegram
 * saves for its own cards, and its id travels with the card. agent_confirm with that id claims
 * the row exactly like the bot does: pending -> confirmed once, not after expires_at, back to
 * pending when the tool fails. So a «yes» in Telegram and a tap in the app can never both run it.
 * agent_confirm without an id (older app builds) runs as before and touches no row.
 */

// deno-lint-ignore no-explicit-any
type Sb = { from: (table: string) => any };

export const PENDING_TABLE = "telegram_pending_tools";

/** The sentences Telegram already answers with for the same two cases. */
export const CARD_ALREADY_HANDLED = "الطلب ده اتصرف فيه خلاص.";
export const CARD_EXPIRED = "الطلب ده عدى عليه وقت طويل — ابعته تاني لو لسه عايزه.";

export type CardStop = {
  ok: false;
  error: "card_already_handled" | "card_expired" | "card_missing";
  summary: string;
};

type Card = { tool?: unknown; input?: unknown; summary?: unknown; [k: string]: unknown };

const MAX_CARDS = 10;

/**
 * Saves each card of an app turn and returns the payload with `pending_id` on every saved
 * card. A card that could not be saved goes out without an id, so it still confirms the old way.
 */
export async function parkAppCards<T extends { proposals?: unknown }>(sb: Sb, userId: string, payload: T): Promise<T> {
  const cards = Array.isArray(payload?.proposals) ? payload.proposals as Card[] : [];
  if (cards.length === 0) return payload;
  const out: Card[] = [];
  for (const [i, card] of cards.entries()) {
    if (i >= MAX_CARDS || !card || typeof card.tool !== "string" || card.tool === "" || typeof card.pending_id === "string") {
      out.push(card);
      continue;
    }
    try {
      const { data, error } = await sb.from(PENDING_TABLE).insert({
        user_id: userId,
        chat_id: null,
        channel: "app",
        tool: card.tool,
        input: card.input && typeof card.input === "object" ? card.input : {},
        summary: typeof card.summary === "string" && card.summary ? card.summary : card.tool,
      }).select("id").single();
      const id = (data as { id?: unknown } | null)?.id;
      if (error || typeof id !== "string") {
        console.error("[pendingCard] app card not saved:", String(error?.message ?? "no id").slice(0, 200));
        out.push(card);
        continue;
      }
      out.push({ ...card, pending_id: id });
    } catch (e) {
      console.error("[pendingCard] app card not saved:", (e as Error).message.slice(0, 200));
      out.push(card);
    }
  }
  return { ...payload, proposals: out };
}

/** The id the app sent, or null when it sent none (older builds): then nothing is claimed. */
export function cardIdOf(body: { pending_id?: unknown } | null | undefined): string | null {
  const id = body?.pending_id;
  return typeof id === "string" && /^[0-9a-f-]{36}$/i.test(id) ? id : null;
}

/**
 * Claims the person's card before the tool runs. Returns null when the caller may run it,
 * or the short answer to send instead (already done elsewhere, expired, or not theirs).
 */
export async function claimCard(sb: Sb, userId: string, id: string, tool: string, now = Date.now()): Promise<CardStop | null> {
  const { data: found, error: readError } = await sb.from(PENDING_TABLE)
    .select("id,user_id,tool,status,expires_at")
    .eq("id", id).eq("user_id", userId).maybeSingle();
  const row = found as { id: string; user_id: string; tool: string; status: string; expires_at: string } | null;
  if (readError || !row || row.user_id !== userId || row.tool !== tool) {
    return { ok: false, error: "card_missing", summary: CARD_ALREADY_HANDLED };
  }
  if (row.status !== "pending") return { ok: false, error: "card_already_handled", summary: CARD_ALREADY_HANDLED };
  if (new Date(row.expires_at).getTime() < now) {
    await sb.from(PENDING_TABLE).update({ status: "cancelled" }).eq("id", id).eq("status", "pending");
    return { ok: false, error: "card_expired", summary: CARD_EXPIRED };
  }
  const { data: claimed, error } = await sb.from(PENDING_TABLE)
    .update({ status: "confirmed" })
    .eq("id", id).eq("status", "pending")
    .select("id");
  if (error) return { ok: false, error: "card_missing", summary: CARD_ALREADY_HANDLED };
  return Array.isArray(claimed) && claimed.length > 0 ? null : { ok: false, error: "card_already_handled", summary: CARD_ALREADY_HANDLED };
}

/** Back to pending: the tool did not run, so the person can confirm again from either screen. */
export async function releaseCard(sb: Sb, id: string): Promise<void> {
  await sb.from(PENDING_TABLE).update({ status: "pending" }).eq("id", id).eq("status", "confirmed");
}

/**
 * agent_confirm's gate. No id: `run` as before. With an id: claim first, run only when claimed,
 * and release the card when the run did not succeed.
 */
export async function confirmWithCard<T extends { ok: boolean }>(
  sb: Sb,
  userId: string,
  body: { pending_id?: unknown; tool?: unknown } | null | undefined,
  run: () => Promise<T>,
  now = Date.now(),
): Promise<T | CardStop> {
  const id = cardIdOf(body);
  if (!id) return await run();
  const stop = await claimCard(sb, userId, id, String(body?.tool ?? ""), now);
  if (stop) return stop;
  let result: T;
  try {
    result = await run();
  } catch (e) {
    await releaseCard(sb, id);
    throw e;
  }
  if (!result.ok) await releaseCard(sb, id);
  return result;
}
