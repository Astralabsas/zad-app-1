// zad-mcp: the family home as an MCP connector for outside assistants (Muse, Claude, ChatGPT).
//
// Off unless ZAD_MCP=1. Before it is turned on, OAuth tokens issued to other apps must be locked out of the
// REST API: a Supabase OAuth token carries the customer's whole account, and scopes do not limit tables.
//
// The tools are the whole surface on purpose: no money, no health, nothing about children, and no account of a
// child. Medical appointments are counted, never described. Writes go through zad_commit_intent only.
// Offers (ZAD_MCP_OFFERS=1) carry our tracked links, so every answer with one carries the disclosure too.

import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { householdFamilyId, householdFilter } from "../_shared/household.ts";
import { isMinorAccount } from "../_shared/minor.ts";
import { affiliateDisclosure } from "../zad-brain/affiliateBasket.ts";
import { commitIntent, confirmEventKey } from "../zad-brain/commitIntent.ts";
import { type DealRow, resolveCountry, shapeDeals } from "../get-user-deals/deals.ts";

export type Env = (name: string) => string | undefined;
type Args = Record<string, unknown>;
type Rpc = { jsonrpc?: unknown; id?: unknown; method?: unknown; params?: unknown };

const VERSIONS = ["2025-06-18", "2025-03-26"];
const MAX_BODY = 20_000;
const OFFERS_LIMIT = 10;

const on = (env: Env, name: string) => (env(name) ?? "").trim() === "1";

const TOOLS = [
  {
    name: "get_shopping_list",
    title: "Home shopping list",
    description: "The items the household still has to buy.",
    inputSchema: { type: "object", properties: {}, additionalProperties: false },
    annotations: { readOnlyHint: true, openWorldHint: false },
  },
  {
    name: "add_shopping_item",
    title: "Add to the home shopping list",
    description: "Adds one item to the household's shared shopping list. If it is already there, the quantity goes up.",
    inputSchema: {
      type: "object",
      properties: {
        item_name: { type: "string", minLength: 2, maxLength: 120 },
        quantity: { type: "number", exclusiveMinimum: 0, maximum: 999 },
      },
      required: ["item_name"],
      additionalProperties: false,
    },
    annotations: { readOnlyHint: false, destructiveHint: false, openWorldHint: false },
  },
  {
    name: "get_upcoming_appointments",
    title: "My next appointments",
    description: "The signed-in person's own appointments in the next 14 days. Medical ones are only counted.",
    inputSchema: { type: "object", properties: {}, additionalProperties: false },
    annotations: { readOnlyHint: true, openWorldHint: false },
  },
];

const OFFERS_TOOL = {
  name: "find_offers",
  title: "Store offers and coupon codes",
  description: "Current store offers and coupon codes for the customer's country. Links are affiliate links: " +
    "always show the returned disclosure next to them.",
  inputSchema: {
    type: "object",
    properties: { store: { type: "string", maxLength: 60 } },
    additionalProperties: false,
  },
  annotations: { readOnlyHint: true, openWorldHint: true },
};

export function toolsFor(env: Env) {
  return on(env, "ZAD_MCP_OFFERS") ? [...TOOLS, OFFERS_TOOL] : TOOLS;
}

class Refused extends Error {}

function must<T>(r: { data: T; error: { message: string } | null }): T {
  if (r.error) throw new Error(r.error.message);
  return r.data;
}

async function openList(sb: SupabaseClient, userId: string) {
  const rows = must(
    await sb.from("zad_shopping_list").select("id,item_name,quantity")
      .or(householdFilter(userId, await householdFamilyId(sb, userId)))
      .eq("is_purchased", false).limit(200),
  );
  return (rows ?? []) as Array<{ id: string; item_name: string; quantity: number }>;
}

async function callTool(sb: SupabaseClient, userId: string, name: string, args: Args, now: number): Promise<unknown> {
  if (name === "get_shopping_list") {
    return { items: (await openList(sb, userId)).map(({ item_name, quantity }) => ({ item_name, quantity })) };
  }
  if (name === "add_shopping_item") {
    const item = typeof args.item_name === "string" ? args.item_name.trim() : "";
    const quantity = args.quantity ?? 1;
    if (item.length < 2 || item.length > 120) throw new Refused("item_name must be 2 to 120 characters");
    if (typeof quantity !== "number" || !(quantity > 0 && quantity <= 999)) {
      throw new Refused("quantity must be a number above 0 and up to 999");
    }
    const match = (await openList(sb, userId)).find((r) => r.item_name.trim().toLowerCase() === item.toLowerCase());
    const input = { item_name: item, quantity };
    // The assistant may retry a call it lost the answer to: same item and amount within 10 minutes is one write.
    const eventKey = `mcp:${await confirmEventKey(null, input, now)}`;
    const res = await commitIntent(sb, userId, { source: "app_chat", eventKey }, name, input, "shopping.added", {
      ...(match ? { item_id: match.id } : {}),
      ...input,
    });
    if (!res.ok) {
      if (res.reason.startsWith("rpc:")) throw new Error(res.reason);
      throw new Refused(`not added: ${res.reason}`);
    }
    return { added: !res.duplicate, already_done: res.duplicate, item_name: item, quantity_on_list: res.after };
  }
  if (name === "get_upcoming_appointments") {
    const rows = must(
      await sb.from("zad_appointments").select("title,kind,starts_at")
        .eq("user_id", userId).eq("status", "upcoming")
        .gte("starts_at", new Date(now).toISOString())
        .lte("starts_at", new Date(now + 14 * 86_400_000).toISOString())
        .order("starts_at").limit(50),
    ) as Array<{ title: string; kind: string; starts_at: string }> | null;
    const open = (rows ?? []).filter((r) => r.kind !== "medical");
    return {
      appointments: open.map(({ title, starts_at }) => ({ title, starts_at })),
      private_medical_count: (rows ?? []).length - open.length,
    };
  }
  // find_offers
  const user = must(
    await sb.from("zad_users").select("country,travel_country,ui_language").eq("id", userId).maybeSingle(),
  ) as { country?: string | null; travel_country?: string | null; ui_language?: string | null } | null;
  const country = resolveCountry(null, user);
  const rows = must(
    await sb.from("zad_coupons")
      .select("source,external_id,country_code,store,title,code,category,click_url,logo_url,payout_percent,is_trending,valid_until")
      .eq("active", true).not("click_url", "is", null)
      .in("country_code", country ? [country, "GLOBAL"] : ["GLOBAL"])
      .or(`valid_until.is.null,valid_until.gt.${new Date(now).toISOString()}`).limit(500),
  );
  const store = typeof args.store === "string" ? args.store.trim().toLowerCase() : "";
  const offers = shapeDeals((rows ?? []) as DealRow[], country).available_coupons
    .filter((d) => !store || d.store.toLowerCase().includes(store))
    .slice(0, OFFERS_LIMIT)
    .map((d) => ({ store: d.store, title: d.title, code: d.code, url: d.click_url, valid_until: d.valid_until }));
  return { offers, disclosure: affiliateDisclosure(user?.ui_language, country) };
}

const json = (body: unknown, status = 200, headers: Record<string, string> = {}) =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json", ...headers } });

export interface Deps {
  env: Env;
  sb: SupabaseClient;
  /** The account behind a bearer token, or null. */
  userOf: (token: string) => Promise<string | null>;
  now?: () => number;
}

export async function handle(req: Request, deps: Deps): Promise<Response> {
  const { env, sb } = deps;
  if (!on(env, "ZAD_MCP")) return json({ error: "feature_disabled" }, 404);
  const base = (env("SUPABASE_URL") ?? "").replace(/\/+$/, "");
  const resource = `${base}/functions/v1/zad-mcp`;

  if (req.method === "GET" && new URL(req.url).pathname.endsWith("/.well-known/oauth-protected-resource")) {
    return json({ resource, authorization_servers: [`${base}/auth/v1`], bearer_methods_supported: ["header"] });
  }
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405, { allow: "POST" });

  const token = /^Bearer\s+(\S+)$/i.exec(req.headers.get("authorization") ?? "")?.[1];
  const userId = token ? await deps.userOf(token) : null;
  if (!userId) {
    return json({ error: "unauthorized" }, 401, {
      "www-authenticate": `Bearer resource_metadata="${resource}/.well-known/oauth-protected-resource"`,
    });
  }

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
  if (msg.id === undefined) return new Response(null, { status: 202 }); // a notification wants no answer
  const ok = (result: unknown) => json({ jsonrpc: "2.0", id: msg.id, result });
  const params = (msg.params && typeof msg.params === "object" ? msg.params : {}) as Args;

  if (msg.method === "ping") return ok({});
  if (msg.method === "initialize") {
    return ok({
      protocolVersion: VERSIONS.includes(String(params.protocolVersion)) ? params.protocolVersion : VERSIONS[0],
      capabilities: { tools: {} },
      serverInfo: { name: "zad", title: "Zad family home", version: "1.0.0" },
    });
  }
  const tools = toolsFor(env);
  if (msg.method === "tools/list") return ok({ tools });
  if (msg.method !== "tools/call") return fail(msg.id, -32601, "method not found");
  const name = String(params.name ?? "");
  if (!tools.some((t) => t.name === name)) return fail(msg.id, -32602, "unknown tool");

  const refuse = (text: string) => ok({ content: [{ type: "text", text }], isError: true });
  try {
    if (await isMinorAccount(sb, userId)) return refuse("This connector is for adult accounts only.");
    const gate = must(await sb.rpc("zad_rate_take", { p_user: userId, p_bucket: "mcp", p_per_minute: 30, p_per_day: 500 }));
    if ((gate as { ok?: boolean } | null)?.ok !== true) return refuse("Too many requests. Try again later.");
    const args = (params.arguments && typeof params.arguments === "object" ? params.arguments : {}) as Args;
    const data = await callTool(sb, userId, name, args, (deps.now ?? Date.now)());
    return ok({ content: [{ type: "text", text: JSON.stringify(data) }] });
  } catch (e) {
    if (e instanceof Refused) return refuse(e.message);
    console.error(`[zad-mcp] ${name} failed:`, (e as Error).message);
    return refuse("Zad could not answer right now. Nothing was confirmed; check the list before trying again.");
  }
}
