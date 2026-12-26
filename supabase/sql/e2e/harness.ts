// What every whole-app e2e needs around the real edge functions: a gateway in front of PostgREST, signed-in people,
// Telegram's API and the outside world. The test file brings the family, the conversation and the model's answers.
// STAND-INS, and nothing else: the model provider (onModel), Telegram's own API, GoTrue's /auth/v1/user.

export const REST = Deno.env.get("E2E_URL")!;
const SERVICE_KEY = Deno.env.get("E2E_KEY")!;
const SECRET = Deno.env.get("E2E_SECRET")!;
export const HOOK = "e2e-webhook-secret";

// ---------- assertions ----------
let passed = 0;
const failed: string[] = [];
export function check(ok: boolean, label: string, seen?: unknown) {
  if (ok) passed++, console.log(`ok  ${label}`);
  else {
    failed.push(label);
    console.log(`FAIL ${label}${seen === undefined ? "" : ` :: ${JSON.stringify(seen).slice(0, 600)}`}`);
  }
}
/** Last line of a passing run: «e2e: all checks passed». */
export function finish(): never {
  if (restErrors.length) console.log(`--- gateway 4xx (${restErrors.length})\n${[...new Set(restErrors)].join("\n")}`);
  console.log(failed.length ? `e2e: ${failed.length} of ${passed + failed.length} checks failed` : "e2e: all checks passed");
  Deno.exit(failed.length ? 1 : 0);
}

// ---------- JWT ----------
const enc = new TextEncoder();
const b64 = (b: Uint8Array) => btoa(String.fromCharCode(...b)).replace(/=+$/, "").replace(/\+/g, "-").replace(/\//g, "_");
const hmac = await crypto.subtle.importKey("raw", enc.encode(SECRET), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
const sign = async (body: string) => b64(new Uint8Array(await crypto.subtle.sign("HMAC", hmac, enc.encode(body))));
export async function jwt(sub: string): Promise<string> {
  const body = `${b64(enc.encode('{"alg":"HS256","typ":"JWT"}'))}.${b64(enc.encode(JSON.stringify({ role: "authenticated", sub })))}`;
  return `${body}.${await sign(body)}`;
}
async function verify(token: string): Promise<string | null> {
  const [h, p, s] = token.split(".");
  if (!s || (await sign(`${h}.${p}`)) !== s) return null;
  return JSON.parse(atob(p.replace(/-/g, "+").replace(/_/g, "/"))).sub ?? null;
}

// ---------- gateway ----------
const handlers: Record<string, (req: Request) => Response | Promise<Response>> = {};
export const restErrors: string[] = [];
export const realFetch = globalThis.fetch;
const gateway = Deno.serve({ port: 0, onListen: () => {} }, async (req) => {
  const url = new URL(req.url);
  if (url.pathname.startsWith("/rest/v1")) {
    const res = await realFetch(REST + url.pathname.slice("/rest/v1".length) + url.search, {
      method: req.method,
      headers: req.headers,
      body: req.body ? await req.arrayBuffer() : undefined,
    });
    const body = await res.arrayBuffer();
    if (res.status >= 400) {
      restErrors.push(`${res.status} ${req.method} ${url.pathname} ${new TextDecoder().decode(body).slice(0, 200)}`);
    }
    return new Response(res.status === 204 ? null : body, { status: res.status, headers: res.headers });
  }
  if (url.pathname === "/auth/v1/user") {
    const id = await verify((req.headers.get("authorization") ?? "").replace(/^Bearer /i, ""));
    return id
      ? Response.json({ id, aud: "authenticated", role: "authenticated" })
      : Response.json({ message: "bad jwt" }, { status: 401 });
  }
  const fn = handlers[url.pathname.replace("/functions/v1/", "")];
  if (fn) return await fn(req);
  restErrors.push(`404 ${req.method} ${url.pathname}`);
  return new Response("not found", { status: 404 });
});
export const BASE = `http://127.0.0.1:${gateway.addr.port}`;

// ---------- the outside world (stand-in 1: the model provider) ----------
/** Answers a request to a model host; the raw body is the provider's own format. */
let model: (url: URL, body: string) => Response | Promise<Response> = () => new Response("no model", { status: 503 });
export function onModel(answer: typeof model) {
  model = answer;
}
globalThis.fetch = (async (input: RequestInfo | URL, init?: RequestInit) => {
  const req = new Request(input, init);
  const url = new URL(req.url);
  if (url.hostname === "127.0.0.1" || url.hostname === "localhost") return await realFetch(req);
  if (url.hostname === "generativelanguage.googleapis.com" || url.hostname === "api.groq.com") {
    const raw = await req.text();
    if (url.pathname.includes(":embedContent")) return Response.json({ embedding: { values: Array(768).fill(0) } });
    return await model(url, raw);
  }
  if (url.hostname === "api.telegram.org") return Response.json({ ok: true, result: { url: "" } });
  throw new Error(`e2e: outside call refused: ${url.hostname}${url.pathname.replace(/bot[^/]+/, "bot")}`);
}) as typeof fetch;

/** A Gemini reply, streamed or not. */
export function geminiReply(url: URL, part: unknown): Response {
  const answer = {
    candidates: [{ content: { role: "model", parts: [part] }, finishReason: "STOP" }],
    usageMetadata: { promptTokenCount: 1, candidatesTokenCount: 1, totalTokenCount: 2 },
  };
  return url.pathname.includes(":streamGenerateContent")
    ? new Response(`data: ${JSON.stringify(answer)}\n\n`, { headers: { "content-type": "text/event-stream" } })
    : Response.json(answer);
}

// ---------- Telegram's API (stand-in 2) ----------
export type Sent = {
  method: string; chat_id?: number; text?: string;
  reply_markup?: { inline_keyboard?: { text: string; callback_data?: string }[][] };
};
export const sent: Sent[] = [];
let messageId = 100;
const nodeFetch = (await import("npm:node-fetch@2")).default as unknown as { default: unknown };
nodeFetch.default = async (url: string | URL, opts: { body?: unknown }) => {
  const method = String(url).split("/").pop()!;
  let payload: Record<string, unknown> = {};
  const body = opts?.body as unknown;
  if (typeof body === "string") payload = JSON.parse(body);
  else if (body) {
    const chunks: Uint8Array[] = [];
    for await (const c of body as AsyncIterable<Uint8Array>) chunks.push(c);
    payload = JSON.parse(await new Blob(chunks).text());
  }
  if (typeof payload.reply_markup === "string") payload.reply_markup = JSON.parse(payload.reply_markup);
  sent.push({ method, ...payload } as Sent);
  const result = method === "getMe"
    ? { id: 1, is_bot: true, first_name: "zad", username: "zad_e2e_bot", can_join_groups: false, can_read_all_group_messages: false, supports_inline_queries: false }
    : method.startsWith("send") || method.startsWith("edit")
    ? { message_id: ++messageId, date: 0, chat: { id: payload.chat_id ?? 0, type: "private" }, text: payload.text ?? "" }
    : true;
  const json = { ok: true, result };
  return { ok: true, status: 200, json: () => Promise.resolve(json), text: () => Promise.resolve(JSON.stringify(json)) };
};

// ---------- the real functions ----------
/** Work the functions leave running after they answer (EdgeRuntime.waitUntil). */
const background: Promise<unknown>[] = [];
export async function settle(ms = 5000) {
  while (background.length) {
    const batch = background.splice(0).map((p) => p.catch(() => {}));
    let timer = 0;
    await Promise.race([Promise.all(batch), new Promise((r) => timer = setTimeout(r, ms))]);
    clearTimeout(timer);
  }
}
/** Loads the unmodified index.ts of each function. [env] adds the secrets this test needs. */
export async function load(names: readonly string[], env: Record<string, string>) {
  const secrets = {
    SUPABASE_URL: BASE, SUPABASE_SERVICE_ROLE_KEY: SERVICE_KEY, SUPABASE_ANON_KEY: SERVICE_KEY,
    // Production picks the provider by secret; the code default is another one.
    ZAD_PROVIDER: "gemini", TELEGRAM_BOT_TOKEN: "1:e2e-not-a-real-token", TELEGRAM_WEBHOOK_SECRET: HOOK, ...env,
  };
  for (const [name, value] of Object.entries(secrets)) Deno.env.set(name, value);
  const realServe = Deno.serve;
  for (const name of names) {
    // deno-lint-ignore no-explicit-any
    (Deno as any).serve = (a: any, b?: any) => {
      handlers[name] = typeof a === "function" ? a : b ?? a.handler;
      return { finished: Promise.resolve(), shutdown: () => Promise.resolve() };
    };
    await import(`../../functions/${name}/index.ts`);
  }
  Deno.serve = realServe;
}
/** As in production, late work is waited for by the runtime; here by settle(). */
export function runInBackground() {
  (globalThis as { EdgeRuntime?: unknown }).EdgeRuntime = { waitUntil: (p: Promise<unknown>) => void background.push(p) };
}

// ---------- the database, as the service and as a person ----------
// deno-lint-ignore no-explicit-any
export async function db(method: string, path: string, body?: unknown): Promise<any> {
  return await rest(method, path, SERVICE_KEY, body);
}
// deno-lint-ignore no-explicit-any
export async function rpcAs(user: string, fn: string, args: unknown = {}): Promise<any> {
  return await rest("POST", `rpc/${fn}`, await jwt(user), args);
}
// deno-lint-ignore no-explicit-any
export async function as(user: string, method: string, path: string, body?: unknown): Promise<any> {
  return await rest(method, path, await jwt(user), body);
}
// deno-lint-ignore no-explicit-any
async function rest(method: string, path: string, key: string, body?: unknown): Promise<any> {
  const res = await realFetch(`${REST}/${path}`, {
    method,
    headers: {
      authorization: `Bearer ${key}`,
      "content-type": "application/json",
      ...(path.startsWith("rpc/") ? {} : { prefer: "return=representation,resolution=merge-duplicates" }),
    },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const text = await res.text();
  if (!res.ok) throw new Error(`${method} ${path}: ${res.status} ${text}`);
  return text ? JSON.parse(text) : null;
}

// ---------- the two channels ----------
// deno-lint-ignore no-explicit-any
export async function brain(user: string, body: unknown): Promise<{ status: number; data: any }> {
  const res = await realFetch(`${BASE}/functions/v1/zad-brain`, {
    method: "POST",
    headers: { authorization: `Bearer ${await jwt(user)}`, "content-type": "application/json" },
    body: JSON.stringify(body),
  });
  const text = await res.text();
  if (!res.headers.get("content-type")?.includes("event-stream")) return { status: res.status, data: JSON.parse(text) };
  const frames = text.split("\n").filter((l) => l.startsWith("data:")).map((l) => JSON.parse(l.slice(5)));
  return { status: res.status, data: frames.findLast((f) => f.proposals || f.reply) ?? { frames } };
}

let updateId = 1;
const from = (chat: number) => ({ id: chat, is_bot: false, first_name: "t", language_code: "ar" });
async function webhook(update: Record<string, unknown>): Promise<Sent[]> {
  const start = sent.length;
  const res = await realFetch(`${BASE}/functions/v1/zad-telegram-bot`, {
    method: "POST",
    headers: { "content-type": "application/json", "X-Telegram-Bot-Api-Secret-Token": HOOK },
    body: JSON.stringify({ update_id: updateId++, ...update }),
  });
  await res.text();
  return sent.slice(start);
}
export async function telegramSays(chat: number, text: string) {
  const replies = await webhook({
    message: { message_id: ++messageId, date: Math.floor(Date.now() / 1000), chat: { id: chat, type: "private" }, from: from(chat), text },
  });
  return { replies, card: replies.findLast((s) => s.reply_markup?.inline_keyboard?.length) };
}
/** Presses the [index]th button of a card the bot sent. */
export async function telegramPresses(chat: number, card: Sent, index = 0) {
  return await webhook({
    callback_query: {
      id: String(updateId), chat_instance: "e2e", from: from(chat), data: card.reply_markup!.inline_keyboard!.flat()[index].callback_data,
      message: { message_id: messageId, date: Math.floor(Date.now() / 1000), chat: { id: chat, type: "private" }, text: card.text ?? "", reply_markup: card.reply_markup },
    },
  });
}
