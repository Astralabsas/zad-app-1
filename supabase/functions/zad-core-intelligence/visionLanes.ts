/**
 * Which provider may see which photo (owner decision 2026-12-06, ZDR on all Groq accounts).
 *
 *   fridge        Groq first (rotating groqKeys), paid Gemini when Groq fails or answers badly.
 *   receipt       paid Gemini first; Groq is a BACKUP, and only a reply that passes the schema and
 *                 reconciles with its own total is accepted (a wrong amount must never be saved).
 *   glucose, medicine, prescription  paid Gemini only. Health data: Groq is never given these keys.
 *   timetable, statement             paid Gemini only (family / bank data), outside the owner's Groq list.
 *
 * Customer photos never use the free Gemini pool: its terms forbid personal data (keyPool.ts).
 */
import { groqKeys, paidGeminiKeys } from "../_shared/keyPool.ts";

export type VisionKind = "fridge" | "receipt" | "glucose" | "medicine" | "prescription" | "timetable" | "statement";
export type GroqRole = "primary" | "backup" | "never";

const GROQ_ROLE: Record<VisionKind, GroqRole> = {
  fridge: "primary",
  receipt: "backup",
  glucose: "never",
  medicine: "never",
  prescription: "never",
  timetable: "never",
  statement: "never",
};

export const groqRole = (kind: VisionKind): GroqRole => GROQ_ROLE[kind] ?? "never";

/** Default Groq vision model (checked against console.groq.com/docs/vision, 2026-12-06). ZAD_GROQ_VISION_MODEL wins. */
export const DEFAULT_GROQ_VISION_MODEL = "qwen/qwen3.8-27b";

/** Keys a photo of this kind may touch. Groq is empty for every kind that is not allowed there. */
export function visionKeys(kind: VisionKind, env: (name: string) => string | undefined): { gemini: string[]; groq: string[] } {
  return { gemini: paidGeminiKeys(env), groq: groqRole(kind) === "never" ? [] : groqKeys(env) };
}

export function assertGroqVisionAllowed(kind: VisionKind): void {
  if (groqRole(kind) === "never") throw new Error(`vision kind "${kind}" must never be sent to Groq`);
}

export interface VisionIO {
  gemini: () => Promise<string | null>;
  /** Left out (or never called) when the kind may not use Groq. */
  groq?: () => Promise<string | null>;
  /** Schema / reconciliation check on a Groq reply. */
  accept?: (raw: string) => boolean;
}

export async function routeVision(
  kind: VisionKind,
  io: VisionIO,
): Promise<{ content: string | null; lane: "groq" | "gemini" | null }> {
  const role = groqRole(kind);
  const groq = role === "never" ? undefined : io.groq;
  const accept = io.accept ?? (() => true);
  const tryGroq = async (): Promise<string | null> => {
    if (!groq) return null;
    try {
      const raw = await groq();
      return raw && accept(raw) ? raw : null;
    } catch {
      return null;
    }
  };
  if (role === "primary") {
    const viaGroq = await tryGroq();
    if (viaGroq) return { content: viaGroq, lane: "groq" };
  }
  const viaGemini = await io.gemini();
  if (viaGemini) return { content: viaGemini, lane: "gemini" };
  if (role === "backup") {
    const viaGroq = await tryGroq();
    if (viaGroq) return { content: viaGroq, lane: "groq" };
  }
  return { content: null, lane: null };
}

const asMoney = (n: number) => Math.round(n * 100) / 100;

function parseObject(raw: string): Record<string, unknown> | null {
  const m = raw.match(/\{[\s\S]*\}/);
  if (!m) return null;
  try {
    const v = JSON.parse(m[0]);
    return v && typeof v === "object" && !Array.isArray(v) ? v as Record<string, unknown> : null;
  } catch {
    return null;
  }
}

/** Fridge: an object with a non-empty items array of named products. An empty list falls through to Gemini. */
export function fridgeAccept(raw: string): boolean {
  const o = parseObject(raw);
  const items = o?.items;
  return Array.isArray(items) && items.length > 0 &&
    items.every((i) => i && typeof i === "object" && typeof (i as { name?: unknown }).name === "string" && (i as { name: string }).name.trim() !== "");
}

/**
 * Receipt reconciliation: items must carry numeric price and quantity, and the line items must add up to the stated
 * total within max(0.5, 1%). `price` may be a unit price or a line total, so either reading may match; a delivery
 * fee printed on the receipt is allowed on top. A receipt with no items cannot be reconciled and is rejected.
 */
export function receiptReconciles(raw: string): boolean {
  const o = parseObject(raw);
  if (!o) return false;
  const total = o.total;
  const items = o.items;
  if (typeof total !== "number" || !Number.isFinite(total) || total <= 0) return false;
  if (!Array.isArray(items) || items.length === 0) return false;
  let lineSum = 0;
  let qtySum = 0;
  for (const it of items) {
    if (!it || typeof it !== "object") return false;
    const { name, price, quantity } = it as Record<string, unknown>;
    if (typeof name !== "string" || name.trim() === "") return false;
    if (typeof price !== "number" || !Number.isFinite(price) || price < 0) return false;
    const q = quantity === undefined || quantity === null ? 1 : quantity;
    if (typeof q !== "number" || !Number.isFinite(q) || q <= 0) return false;
    lineSum += price;
    qtySum += price * q;
  }
  const fee = typeof o.deliveryFee === "number" && Number.isFinite(o.deliveryFee) && o.deliveryFee > 0 ? o.deliveryFee : 0;
  const tol = Math.max(0.5, total * 0.01);
  return [lineSum, qtySum, lineSum + fee, qtySum + fee].some((s) => Math.abs(asMoney(s) - asMoney(total)) <= tol);
}

export const acceptorFor = (kind: VisionKind): ((raw: string) => boolean) | undefined =>
  kind === "fridge" ? fridgeAccept : kind === "receipt" ? receiptReconciles : undefined;

let groqCursor = 0;

/**
 * One image to Groq, rotating `keys` (a 401/403/429/any failure moves to the next key). fetch is injected for tests.
 * Throws for a kind that may not use Groq, before any key or request is touched.
 */
export async function callGroqVision(opts: {
  kind: VisionKind;
  keys: readonly string[];
  model: string;
  systemPrompt: string;
  userPrompt: string;
  imageBase64: string;
  mimeType: string;
  maxTokens?: number;
  timeoutMs?: number;
  fetchFn?: typeof fetch;
}): Promise<string | null> {
  assertGroqVisionAllowed(opts.kind);
  if (opts.keys.length === 0) return null;
  const doFetch = opts.fetchFn ?? fetch;
  const start = groqCursor++ % opts.keys.length;
  for (let i = 0; i < opts.keys.length; i++) {
    const key = opts.keys[(start + i) % opts.keys.length];
    try {
      const resp = await doFetch("https://api.groq.com/openai/v1/chat/completions", {
        method: "POST",
        headers: { "Authorization": "Bearer " + key, "Content-Type": "application/json" },
        body: JSON.stringify({
          model: opts.model,
          messages: [
            { role: "system", content: opts.systemPrompt },
            {
              role: "user",
              content: [
                { type: "text", text: opts.userPrompt },
                { type: "image_url", image_url: { url: `data:${opts.mimeType};base64,${opts.imageBase64}` } },
              ],
            },
          ],
          temperature: 0.2,
          max_completion_tokens: Math.max(opts.maxTokens ?? 4000, 300),
          response_format: { type: "json_object" },
          reasoning_effort: "none",
        }),
        signal: AbortSignal.timeout(opts.timeoutMs ?? 25_000),
      });
      const data = await resp.json().catch(() => null);
      const text = data?.choices?.[0]?.message?.content;
      if (resp.ok && typeof text === "string" && text.trim()) return text;
    } catch { /* next key */ }
  }
  return null;
}
