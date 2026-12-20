/**
 * Which provider sees which photo (owner decision 2026-12-06: ZDR is on all Groq accounts, and no paid Gemini key
 * (ZAD_PAID_KEY_n) will exist until about 2,000 customers).
 *
 *   Groq pool (groqKeys, ZDR)  PRIMARY lane for every image kind. It is also the only lane that always exists.
 *   paid Gemini (optional)     takes priority for the SENSITIVE kinds when a key is configured; otherwise it is the
 *                              first fallback after Groq.
 *   free Gemini pool           the very last resort, NON-health kinds only (fridge, receipt, timetable). Free-tier terms
 *                              bar personal/health data and the privacy policy says no training, so glucose, medicine,
 *                              prescription (and bank statements) never reach it: they end in a clean "try again /
 *                              enter manually" result instead (index.ts), never a thrown error or a 5xx.
 *
 * A missing paid key is a normal state, never a failure.
 */
import { groqKeys, paidGeminiKeys } from "../_shared/keyPool.ts";

export type VisionKind = "fridge" | "receipt" | "glucose" | "medicine" | "prescription" | "timetable" | "statement";
export type VisionLane = "paid" | "groq" | "free";

/** Paid Gemini goes first for these when a paid key exists. */
const SENSITIVE: ReadonlySet<VisionKind> = new Set(["glucose", "medicine", "prescription", "statement", "timetable"]);
/** Never handed to the free Gemini pool, whatever else fails. */
const NO_FREE_POOL: ReadonlySet<VisionKind> = new Set(["glucose", "medicine", "prescription", "statement"]);
const HEALTH: ReadonlySet<VisionKind> = new Set(["glucose", "medicine", "prescription"]);

export const isSensitiveKind = (kind: VisionKind): boolean => SENSITIVE.has(kind);
export const freePoolAllowed = (kind: VisionKind): boolean => !NO_FREE_POOL.has(kind);
export const isHealthKind = (kind: VisionKind): boolean => HEALTH.has(kind);

/**
 * Default Groq vision model (checked against console.groq.com/docs/vision, 2026-12-06: JSON mode works with images,
 * max 3 images, 20MB). ZAD_GROQ_VISION_MODEL goes first; on a 400/404 the next id is tried before leaving Groq.
 * meta-models/muse-spark-open is a limited preview, so it is only a spare.
 */
export const DEFAULT_GROQ_VISION_MODEL = "qwen/qwen3.8-27b";
export const GROQ_VISION_FALLBACK_MODELS: readonly string[] = ["meta-models/muse-spark-open"];

export const groqVisionModels = (override: string | undefined): string[] => [
  ...new Set([override?.trim() || DEFAULT_GROQ_VISION_MODEL, DEFAULT_GROQ_VISION_MODEL, ...GROQ_VISION_FALLBACK_MODELS]),
];

/** Keys a photo may touch: Groq always, paid Gemini when configured. The free pool is chosen in index.ts, last. */
export function visionKeys(_kind: VisionKind, env: (name: string) => string | undefined): { paid: string[]; groq: string[] } {
  return { paid: paidGeminiKeys(env), groq: groqKeys(env) };
}

/** Lane order for one photo. Pure, so the policy is testable without a network. */
export function visionOrder(kind: VisionKind, have: { paid: boolean; groq: boolean; free: boolean }): VisionLane[] {
  const order: VisionLane[] = isSensitiveKind(kind) ? ["paid", "groq"] : ["groq", "paid"];
  if (freePoolAllowed(kind)) order.push("free");
  return order.filter((lane) => have[lane]);
}

export interface VisionIO {
  /** Left out when no paid key is configured. */
  paid?: () => Promise<string | null>;
  groq?: () => Promise<string | null>;
  /** Only ever called for kinds that may use the free pool. */
  free?: () => Promise<string | null>;
  /** Schema / reconciliation check on a Groq reply; a reply that fails it falls down the chain. */
  accept?: (raw: string) => boolean;
}

export async function routeVision(
  kind: VisionKind,
  io: VisionIO,
): Promise<{ content: string | null; lane: VisionLane | null }> {
  const accept = io.accept ?? (() => true);
  const order = visionOrder(kind, { paid: !!io.paid, groq: !!io.groq, free: !!io.free });
  for (const lane of order) {
    try {
      const raw = await io[lane]!();
      // Only Groq is vetted here; the Gemini lanes were already trusted with these kinds before.
      if (raw && (lane !== "groq" || accept(raw))) return { content: raw, lane };
    } catch (e) {
      console.error(`[vision] ${kind} lane ${lane} threw:`, (e as Error).message);
    }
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

/** Any other kind: at least a JSON object, so unparseable Groq output falls down the chain. */
export const jsonObjectAccept = (raw: string): boolean => parseObject(raw) !== null;

export const acceptorFor = (kind: VisionKind): (raw: string) => boolean =>
  kind === "fridge" ? fridgeAccept : kind === "receipt" ? receiptReconciles : jsonObjectAccept;

let groqCursor = 0;

/**
 * One image to Groq. Models are tried in order; a 400/404 means that model id is bad or gone (model-wide), so the next
 * id is tried. Within a model the keys rotate (401/403/429/any other failure moves to the next key). fetch is
 * injected for tests. Null when nothing answered.
 */
export async function callGroqVision(opts: {
  keys: readonly string[];
  models: readonly string[];
  systemPrompt: string;
  userPrompt: string;
  imageBase64: string;
  mimeType: string;
  maxTokens?: number;
  timeoutMs?: number;
  budgetMs?: number;
  fetchFn?: typeof fetch;
}): Promise<string | null> {
  if (opts.keys.length === 0) return null;
  const doFetch = opts.fetchFn ?? fetch;
  const start = groqCursor++ % opts.keys.length;
  const deadline = Date.now() + (opts.budgetMs ?? 55_000);
  for (const model of opts.models) {
    let modelGone = false;
    for (let i = 0; i < opts.keys.length && !modelGone; i++) {
      const remaining = deadline - Date.now();
      if (remaining < 2000) return null;
      const key = opts.keys[(start + i) % opts.keys.length];
      try {
        const resp = await doFetch("https://api.groq.com/openai/v1/chat/completions", {
          method: "POST",
          headers: { "Authorization": "Bearer " + key, "Content-Type": "application/json" },
          body: JSON.stringify({
            model,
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
            // "none" is documented for Qwen 3.8 only; other models get their default.
            ...(model.startsWith("qwen/") ? { reasoning_effort: "none" } : {}),
          }),
          signal: AbortSignal.timeout(Math.min(opts.timeoutMs ?? 25_000, remaining)),
        });
        const data = await resp.json().catch(() => null);
        const text = data?.choices?.[0]?.message?.content;
        if (resp.ok && typeof text === "string" && text.trim()) return text;
        // Status and error code only: never the photo, the prompt or a key.
        console.warn(`[vision] groq ${model} refused: ${resp.status} ${data?.error?.code ?? data?.error?.type ?? "empty answer"}`);
        if (resp.status === 400 || resp.status === 404) modelGone = true;
      } catch (e) {
        console.warn(`[vision] groq ${model} failed: ${(e as Error).name}`);
      }
    }
  }
  return null;
}
