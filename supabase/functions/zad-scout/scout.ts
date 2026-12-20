// zad-scout: an MCP endpoint for the owner's own assistant (Meta Muse). It hands out generic research tasks
// (country, city, store, currency) and takes back store offers. Every offer is untrusted text: it enters zad_deals
// only after the store's own page, fetched here, shows the exact price. No customer data leaves; off unless
// ZAD_MUSE_SCOUT=1.

import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { secretMatches } from "../_shared/cronSecret.ts";
import { acceptOffer, isTrustedDealUrl } from "../_shared/dealFreshness.ts";

export type Env = (name: string) => string | undefined;
type Args = Record<string, unknown>;
type Rpc = { jsonrpc?: unknown; id?: unknown; method?: unknown; params?: unknown };

const VERSIONS = ["2025-06-18", "2025-03-26"];
const MAX_BODY = 40_000;
const MAX_TASKS = 10;
const MAX_OFFERS = 20;
const MAX_REDIRECTS = 3;
const MAX_PAGE_BYTES = 1_500_000;
const PAGE_TIMEOUT_MS = 8_000;
const CONFIDENCE = 0.5;

const INSTRUCTION = "Official store pages only. Report the exact price shown on the page and the page's URL.";

const TOOLS = [
  {
    name: "get_research_tasks",
    title: "Research tasks",
    description: "Stores to look at for current offers. " + INSTRUCTION,
    inputSchema: { type: "object", properties: {}, additionalProperties: false },
    annotations: { readOnlyHint: true, openWorldHint: false },
  },
  {
    name: "submit_offers",
    title: "Submit store offers",
    description: "Offers found on official store pages. Each is checked against the page itself before it is used.",
    inputSchema: {
      type: "object",
      properties: {
        offers: {
          type: "array",
          minItems: 1,
          maxItems: MAX_OFFERS,
          items: {
            type: "object",
            properties: {
              country: { type: "string" },
              city: { type: "string" },
              store: { type: "string" },
              item_name: { type: "string" },
              price: { type: "number" },
              price_before: { type: "number" },
              currency: { type: "string" },
              source_url: { type: "string" },
              valid_until: { type: "string" },
            },
            required: ["country", "store", "item_name", "price", "currency", "source_url"],
            additionalProperties: false,
          },
        },
      },
      required: ["offers"],
      additionalProperties: false,
    },
    annotations: { readOnlyHint: false, destructiveHint: false, openWorldHint: true },
  },
];

class Refused extends Error {}

export interface Deps {
  env: Env;
  sb: SupabaseClient;
  fetcher: typeof fetch;
  now: () => number;
}

const json = (body: unknown, status = 200, headers: Record<string, string> = {}) =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json", ...headers } });

// ---- the page check ----

const AMAZON = /(^|\.)(amazon|amzn)\.|(^|\.)a\.co$/i;

/** A host we may read: a trusted store domain, and never Amazon (its terms forbid reading its pages). */
function readable(url: string): boolean {
  return isTrustedDealUrl(url) && !AMAZON.test(new URL(url).hostname);
}

const latin = (s: string) =>
  s.replace(/[٠-٩]/g, (d) => String(d.charCodeAt(0) - 0x660)).replace(/[۰-۹]/g, (d) => String(d.charCodeAt(0) - 0x6f0))
    .replace(/٫/g, ".").replace(/٬/g, ",");

const visible = (html: string) => latin(html.replace(/<(script|style)\b[\s\S]*?<\/\1>/gi, " ").replace(/<[^>]*>/g, " "));

const words = (s: string) =>
  latin(s).toLowerCase().replace(/[\u064B-\u0652\u0640]/g, "").replace(/[أإآ]/g, "ا").replace(/ة/g, "ه").replace(/ى/g, "ي")
    .match(/[\p{L}\p{N}]+/gu) ?? [];

/** Every word of [name] of 3 letters or more is on the page (all its words when none is that long). */
export function namedOnPage(name: string, html: string): boolean {
  const on = new Set(words(visible(html)));
  const all = words(name);
  const long = all.filter((w) => /\p{L}{3}/u.test(w));
  const need = long.length ? long : all;
  return need.length > 0 && need.every((w) => on.has(w));
}

/** Numbers in the visible text of a page, as whole tokens: 12 is not in 120 or 12.95. */
export function pageNumbers(html: string): number[] {
  const text = visible(html);
  const out: number[] = [];
  for (const m of text.matchAll(/(?<![\w\-/=.,])\d[\d,]*(?:\.\d+)?/g)) {
    const t = m[0].replace(/,+$/, "");
    if (/^\d{1,3}(,\d{3})+(\.\d+)?$/.test(t)) out.push(Number(t.replace(/,/g, "")));
    else if (/^\d+,\d{1,2}$/.test(t)) out.push(Number(t.replace(",", ".")));
    else for (const p of t.split(",")) if (p) out.push(Number(p));
  }
  return out;
}

async function readCapped(res: Response): Promise<string> {
  const reader = res.body?.getReader();
  if (!reader) return "";
  const dec = new TextDecoder();
  let text = "";
  let bytes = 0;
  while (bytes < MAX_PAGE_BYTES) {
    const { done, value } = await reader.read();
    if (done) break;
    bytes += value.length;
    text += dec.decode(value, { stream: true });
  }
  await reader.cancel().catch(() => {});
  return text;
}

/** The page's text, or the reason it cannot be used. Redirects are followed by hand and every hop is re-checked. */
async function fetchPage(url: string, fetcher: typeof fetch): Promise<{ text: string } | { reason: string }> {
  let current = url;
  for (let hop = 0; hop <= MAX_REDIRECTS; hop++) {
    if (!readable(current)) return { reason: "redirect_to_untrusted_host" };
    let res: Response;
    try {
      res = await fetcher(current, {
        redirect: "manual",
        signal: AbortSignal.timeout(PAGE_TIMEOUT_MS),
        headers: { accept: "text/html", "user-agent": "ZadScout/1.0" },
      });
    } catch {
      return { reason: "page_unreachable" };
    }
    if ([301, 302, 303, 307, 308].includes(res.status)) {
      await res.body?.cancel().catch(() => {});
      const next = res.headers.get("location");
      try {
        current = new URL(next ?? "", current).toString();
      } catch {
        return { reason: "bad_redirect" };
      }
      continue;
    }
    if (res.status !== 200) {
      await res.body?.cancel().catch(() => {});
      return { reason: `page_status_${res.status}` };
    }
    try {
      return { text: await readCapped(res) };
    } catch {
      return { reason: "page_unreachable" };
    }
  }
  return { reason: "too_many_redirects" };
}

// ---- the offers ----

const str = (v: unknown, max: number, min = 1): string | null =>
  typeof v === "string" && v.trim().length >= min && v.trim().length <= max ? v.trim() : null;
const num = (v: unknown): number | null => typeof v === "number" && Number.isFinite(v) ? v : null;

interface Seed {
  country: string;
  store: string;
  currency: string;
}

/** One offer: null when accepted, otherwise the short reason it was refused. */
async function judge(o: unknown, seeds: Seed[], deps: Deps): Promise<{ reason: string } | { ok: Record<string, unknown> }> {
  if (!o || typeof o !== "object" || Array.isArray(o)) return { reason: "bad_shape" };
  const r = o as Args;
  const country = str(r.country, 2, 2)?.toUpperCase();
  const store = str(r.store, 60);
  const item = str(r.item_name, 80, 2);
  const currency = str(r.currency, 3, 3)?.toUpperCase();
  const url = str(r.source_url, 500, 10);
  const city = r.city === undefined ? "" : str(r.city, 60);
  const until = r.valid_until === undefined ? null : str(r.valid_until, 40);
  if (!country || !store || !item || !currency || !url || city === null || (r.valid_until !== undefined && (until === null || isNaN(Date.parse(until))))) {
    return { reason: "bad_shape" };
  }
  const price = num(r.price);
  if (price === null || !(price > 0) || price > 1_000_000) return { reason: "bad_price" };
  const before = r.price_before === undefined ? null : num(r.price_before);
  if (r.price_before !== undefined && (before === null || !(before > price))) return { reason: "bad_price_before" };

  if (!seeds.some((s) => s.country === country && s.currency === currency && s.store.toLowerCase() === store.toLowerCase())) {
    return { reason: "store_not_allowed" };
  }
  // Checked even when valid_until is given: a made-up date must not stand in for the host check.
  if (!isTrustedDealUrl(url)) return { reason: "untrusted_url" };
  if (!readable(url)) return { reason: "amazon_not_allowed" };
  if (!acceptOffer({ texts: [item], url, validUntil: until }, new Date(deps.now()))) return { reason: "stale_or_untrusted" };

  const page = await fetchPage(url, deps.fetcher);
  if ("reason" in page) return page;
  const numbers = pageNumbers(page.text);
  const shows = (p: number) => numbers.some((n) => Math.abs(n - p) < 1e-9);
  if (!shows(price)) return { reason: "price_not_on_page" };
  // A made-up old price is a made-up discount.
  if (before !== null && !shows(before)) return { reason: "price_before_not_on_page" };
  // The number alone proves nothing: it may be another product's price, or another store's page.
  if (!namedOnPage(item, page.text)) return { reason: "item_not_on_page" };
  const host = new URL(url).hostname.toLowerCase();
  if (!host.includes(words(store).join("")) && !namedOnPage(store, page.text)) return { reason: "store_not_on_page" };

  return {
    ok: {
      country, city: city ?? "", store, item_name: item, price, price_before: before, currency,
      deal_kind: before !== null ? "discount" : "price", valid_until: until,
      source_kind: "scout", source_url: url, confidence: CONFIDENCE,
    },
  };
}

async function loadSeeds(sb: SupabaseClient): Promise<Seed[]> {
  const { data, error } = await sb.from("zad_deal_seed_stores").select("country,store,currency").eq("active", true);
  if (error) throw new Error(error.message);
  return (data ?? []) as Seed[];
}

async function callTool(name: string, args: Args, deps: Deps): Promise<unknown> {
  const { sb } = deps;
  if (name === "get_research_tasks") {
    const seeds = await loadSeeds(sb);
    const { data, error } = await sb.rpc("zad_deal_search_targets", { p_limit: 30 });
    if (error) throw new Error(error.message);
    // Only stores on the owner's own list, and only these four fields: no counts, no ids, nothing from one home.
    const tasks = ((data ?? []) as Array<{ country: string; city?: string | null; store: string; currency: string }>)
      .filter((t) => seeds.some((s) => s.country === t.country && s.currency === t.currency && s.store.toLowerCase() === String(t.store).toLowerCase()))
      .slice(0, MAX_TASKS)
      .map((t) => ({ country: t.country, city: t.city ?? "", store: t.store, currency: t.currency }));
    return { tasks, instruction: INSTRUCTION };
  }
  // submit_offers
  const offers = args.offers;
  if (!Array.isArray(offers) || offers.length < 1 || offers.length > MAX_OFFERS) {
    throw new Refused(`offers must be a list of 1 to ${MAX_OFFERS}`);
  }
  const seeds = await loadSeeds(sb);
  const results: Array<{ item_name: unknown; accepted: boolean; reason?: string }> = [];
  for (const o of offers) {
    const item_name = (o as Args | null)?.item_name;
    const verdict = await judge(o, seeds, deps);
    if ("reason" in verdict) {
      results.push({ item_name, accepted: false, reason: verdict.reason });
      continue;
    }
    const { data, error } = await sb.rpc("zad_deal_put", { p: verdict.ok });
    const put = data as { ok?: boolean; reason?: string } | null;
    if (error || put?.ok !== true) results.push({ item_name, accepted: false, reason: `not_saved:${put?.reason ?? "rpc_failed"}` });
    else results.push({ item_name, accepted: true });
  }
  return { results };
}

// ---- MCP over stateless Streamable HTTP ----

export async function handle(req: Request, deps: Deps): Promise<Response> {
  if ((deps.env("ZAD_MUSE_SCOUT") ?? "").trim() !== "1") return json({ error: "feature_disabled" }, 404);
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405, { allow: "POST" });
  const token = /^Bearer\s+(\S+)$/i.exec(req.headers.get("authorization") ?? "")?.[1] ?? null;
  if (!(await secretMatches(token, "ZAD_SCOUT_SECRET"))) return json({ error: "unauthorized" }, 401);

  const raw = await req.text();
  const fail = (id: unknown, code: number, message: string, status = 200) =>
    json({ jsonrpc: "2.0", id: id ?? null, error: { code, message } }, status);
  if (raw.length > MAX_BODY) return fail(null, -32600, "request too large", 413);
  let msg: Rpc;
  try {
    msg = JSON.parse(raw);
  } catch {
    return fail(null, -32700, "parse error", 400);
  }
  if (!msg || typeof msg !== "object" || Array.isArray(msg) || msg.jsonrpc !== "2.0" || typeof msg.method !== "string") {
    return fail(null, -32600, "invalid request", 400);
  }
  if (msg.id === undefined) return new Response(null, { status: 202 });
  const ok = (result: unknown) => json({ jsonrpc: "2.0", id: msg.id, result });
  const params = (msg.params && typeof msg.params === "object" ? msg.params : {}) as Args;

  if (msg.method === "ping") return ok({});
  if (msg.method === "initialize") {
    return ok({
      protocolVersion: VERSIONS.includes(String(params.protocolVersion)) ? params.protocolVersion : VERSIONS[0],
      capabilities: { tools: {} },
      serverInfo: { name: "zad-scout", title: "Zad scout", version: "1.0.0" },
    });
  }
  if (msg.method === "tools/list") return ok({ tools: TOOLS });
  if (msg.method !== "tools/call") return fail(msg.id, -32601, "method not found");
  const name = String(params.name ?? "");
  if (!TOOLS.some((t) => t.name === name)) return fail(msg.id, -32602, "unknown tool");

  const refuse = (text: string) => ok({ content: [{ type: "text", text }], isError: true });
  try {
    const args = (params.arguments && typeof params.arguments === "object" ? params.arguments : {}) as Args;
    return ok({ content: [{ type: "text", text: JSON.stringify(await callTool(name, args, deps)) }] });
  } catch (e) {
    if (e instanceof Refused) return refuse(e.message);
    console.error(`[zad-scout] ${name} failed:`, (e as Error).message);
    return refuse("Zad could not answer right now. Nothing was saved.");
  }
}
