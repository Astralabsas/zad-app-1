// One family journey through the app path and the Telegram path.
// REAL: zad-brain and zad-telegram-bot code (both index.ts, unmodified), PostgreSQL with the repo's migrations,
// PostgREST, the consent and privacy rules in SQL, and the view RPCs the app screens read.
// STAND-INS, and nothing else:
//   1. the AI provider's HTTP answer (scripted below), so this says nothing about what a real model understands;
//   2. Telegram's own API (node-fetch, which grammY uses, is replaced), so nothing about a real phone or chat;
//   3. the sign-in check: the gateway verifies the HS256 JWT itself in place of GoTrue's /auth/v1/user.
// The app's Dart code does not run: its requests are reproduced as agent_remote.dart builds them.
// The database holds only the migrations this journey needs, so some of the brain's context reads fail and are
// treated as empty; every one is listed at the end of the run.

const REST = Deno.env.get("E2E_URL")!;
const SERVICE_KEY = Deno.env.get("E2E_KEY")!;
const SECRET = Deno.env.get("E2E_SECRET")!;
const HOOK = "e2e-webhook-secret";

// ---------- assertions ----------
let failures = 0;
function check(ok: boolean, label: string, seen?: unknown) {
  if (ok) console.log(`ok  ${label}`);
  else {
    failures++;
    console.log(`FAIL ${label}${seen === undefined ? "" : ` :: ${JSON.stringify(seen).slice(0, 600)}`}`);
  }
}

// ---------- JWT ----------
const enc = new TextEncoder();
const b64 = (b: Uint8Array) => btoa(String.fromCharCode(...b)).replace(/=+$/, "").replace(/\+/g, "-").replace(/\//g, "_");
const hmac = await crypto.subtle.importKey("raw", enc.encode(SECRET), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
const sign = async (body: string) => b64(new Uint8Array(await crypto.subtle.sign("HMAC", hmac, enc.encode(body))));
async function jwt(sub: string): Promise<string> {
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
const restErrors: string[] = [];
const realFetch = globalThis.fetch;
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
const BASE = `http://127.0.0.1:${gateway.addr.port}`;

// ---------- the model provider (stand-in 1) ----------
const modelRequests: { user: string; body: string }[] = [];
let speaker = "";
const PURCHASE = {
  amount: 120,
  txn_kind: "expense",
  title: "دوا الضغط لماما",
  category: "الرعاية الصحية",
  for_person: "ماما",
  lines: [{ name: "دوا الضغط", to: "pharmacy" }],
};
function modelAnswer(raw: string): unknown {
  const req = JSON.parse(raw);
  const answered = (req.contents ?? []).some((c: { parts?: { functionResponse?: unknown }[] }) =>
    c.parts?.some((p) => p.functionResponse)
  );
  const hasTools = JSON.stringify(req.tools ?? []).includes("log_transaction");
  const part = hasTools && !answered
    ? { functionCall: { name: "log_transaction", args: PURCHASE } }
    : { text: "تمام." };
  return {
    candidates: [{ content: { role: "model", parts: [part] }, finishReason: "STOP" }],
    usageMetadata: { promptTokenCount: 1, candidatesTokenCount: 1, totalTokenCount: 2 },
  };
}
globalThis.fetch = (async (input: RequestInfo | URL, init?: RequestInit) => {
  const req = new Request(input, init);
  const url = new URL(req.url);
  if (url.hostname === "127.0.0.1" || url.hostname === "localhost") return await realFetch(req);
  if (url.hostname === "generativelanguage.googleapis.com") {
    const raw = await req.text();
    if (url.pathname.includes(":embedContent")) return Response.json({ embedding: { values: Array(768).fill(0) } });
    modelRequests.push({ user: speaker, body: raw });
    const answer = modelAnswer(raw);
    return url.pathname.includes(":streamGenerateContent")
      ? new Response(`data: ${JSON.stringify(answer)}\n\n`, { headers: { "content-type": "text/event-stream" } })
      : Response.json(answer);
  }
  if (url.hostname === "api.telegram.org") return Response.json({ ok: true, result: { url: "" } });
  throw new Error(`e2e: outside call refused: ${url.hostname}${url.pathname.replace(/bot[^/]+/, "bot")}`);
}) as typeof fetch;

// ---------- Telegram's API (stand-in 2) ----------
type Sent = { method: string; chat_id?: number; text?: string; reply_markup?: { inline_keyboard?: { text: string; callback_data?: string }[][] } };
const sent: Sent[] = [];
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

// ---------- load the real functions ----------
Deno.env.set("SUPABASE_URL", BASE);
Deno.env.set("SUPABASE_SERVICE_ROLE_KEY", SERVICE_KEY);
Deno.env.set("SUPABASE_ANON_KEY", SERVICE_KEY);
// Production picks the provider by secret; the code default is another one.
Deno.env.set("ZAD_PROVIDER", "gemini");
Deno.env.set("GEMINI_API_KEY", "e2e-not-a-real-key");
Deno.env.set("TELEGRAM_BOT_TOKEN", "1:e2e-not-a-real-token");
Deno.env.set("TELEGRAM_WEBHOOK_SECRET", HOOK);
const realServe = Deno.serve;
for (const name of ["zad-brain", "zad-telegram-bot"]) {
  // deno-lint-ignore no-explicit-any
  (Deno as any).serve = (a: any, b?: any) => {
    handlers[name] = typeof a === "function" ? a : b ?? a.handler;
    return { finished: Promise.resolve(), shutdown: () => Promise.resolve() };
  };
  await import(`../../functions/${name}/index.ts`);
}
Deno.serve = realServe;

// ---------- household ----------
// zad_events is append-only, so every scenario gets its own identical family instead of a cleanup.
let SON = "", MUM = "", GIRL = "", UNCLE = "";
let CHAT: Record<string, number> = {};
let households = 0;

async function db(method: string, path: string, body?: unknown): Promise<any> {
  const res = await realFetch(`${REST}/${path}`, {
    method,
    headers: {
      authorization: `Bearer ${SERVICE_KEY}`,
      "content-type": "application/json",
      prefer: "return=representation,resolution=merge-duplicates",
    },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const text = await res.text();
  if (!res.ok) throw new Error(`${method} ${path}: ${res.status} ${text}`);
  return text ? JSON.parse(text) : null;
}
async function rpcAs(user: string, fn: string, args: unknown = {}): Promise<any> {
  const res = await realFetch(`${REST}/rpc/${fn}`, {
    method: "POST",
    headers: { authorization: `Bearer ${await jwt(user)}`, "content-type": "application/json" },
    body: JSON.stringify(args),
  });
  const text = await res.text();
  if (!res.ok) throw new Error(`${fn}: ${res.status} ${text}`);
  return JSON.parse(text);
}

async function newHousehold() {
  const n = ++households;
  [SON, MUM, GIRL, UNCLE] = [0, 0, 0, 0].map(() => crypto.randomUUID());
  CHAT = { [SON]: n * 100 + 1, [GIRL]: n * 100 + 3, [UNCLE]: n * 100 + 4 };
  const family = crypto.randomUUID();
  await db("POST", "rpc/e2e_users", { p: [SON, MUM, GIRL, UNCLE] });
  await db("POST", "family_groups", { id: family });
  await db("POST", "family_members", [
    { family_id: family, user_id: SON, role: "member", child_mode: false, alias: "أنا" },
    { family_id: family, user_id: MUM, role: "admin", child_mode: false, alias: "ماما" },
    { family_id: family, user_id: GIRL, role: "child", child_mode: true, alias: "البنت" },
    { family_id: family, user_id: UNCLE, role: "member", child_mode: false, alias: "خالو" },
  ]);
  await db("POST", "zad_family_shares", { family_id: family, owner_id: MUM, viewer_id: SON, scope: "medicines", status: "granted" });
  for (const [user, chat] of Object.entries(CHAT)) {
    await db("POST", "telegram_bindings", {
      user_id: user, chat_id: chat, binding_code: `e2e-${chat}`,
      code_expires_at: "2099-01-01T00:00:00Z", bound_at: "2026-01-01T00:00:00Z", country_asked_at: "2026-01-01T00:00:00Z",
    });
  }
  await db("POST", "zad_pharmacy_items", [
    { user_id: MUM, name: "دوا الضغط", remaining_quantity: 4, unit: "قرص", daily_dose_count: 1, is_private: false },
    { user_id: MUM, name: "جلوكوفاج", remaining_quantity: 20, unit: "قرص", daily_dose_count: 2, is_private: false },
    { user_id: MUM, name: "دوا سري", remaining_quantity: 7, unit: "قرص", daily_dose_count: 1, is_private: true },
  ]);
  const item = (await db("GET", `zad_pharmacy_items?user_id=eq.${MUM}&name=eq.${encodeURIComponent("دوا الضغط")}`))[0];
  await db("POST", "zad_pharmacy_restocks", { id: crypto.randomUUID(), user_id: MUM, item_id: item.id, quantity: 30 });
}

// ---------- the two channels ----------
const SAID = "اشتريت دوا الضغط لماما ب١٢٠";
async function brain(user: string, body: unknown): Promise<{ status: number; data: any }> {
  speaker = user;
  const res = await realFetch(`${BASE}/functions/v1/zad-brain`, {
    method: "POST",
    headers: { authorization: `Bearer ${await jwt(user)}`, "content-type": "application/json" },
    body: JSON.stringify(body),
  });
  const text = await res.text();
  if (!res.headers.get("content-type")?.includes("event-stream")) {
    return { status: res.status, data: JSON.parse(text) };
  }
  const frames = text.split("\n").filter((l) => l.startsWith("data:")).map((l) => JSON.parse(l.slice(5)));
  return { status: res.status, data: frames.findLast((f) => f.proposals || f.reply) ?? { frames } };
}
const appSays = (user: string) =>
  brain(user, { action: "agent_turn_stream", message: SAID, voice_mode: false, language: "ar", request_id: crypto.randomUUID(), history: [] });
const appConfirms = (user: string, p: { tool: string; input: unknown }, extra: Record<string, unknown> = {}) =>
  brain(user, { action: "agent_confirm", tool: p.tool, input: p.input, source: "confirm", ...extra });

let updateId = 1;
async function webhook(user: string, update: Record<string, unknown>) {
  speaker = user;
  const res = await realFetch(`${BASE}/functions/v1/zad-telegram-bot`, {
    method: "POST",
    headers: { "content-type": "application/json", "X-Telegram-Bot-Api-Secret-Token": HOOK },
    body: JSON.stringify({ update_id: updateId++, ...update }),
  });
  await res.text();
  return res.status;
}
const from = (chat: number) => ({ id: chat, is_bot: false, first_name: "t", language_code: "ar" });
async function telegramSays(user: string) {
  const start = sent.length;
  const chat = CHAT[user];
  await webhook(user, {
    message: { message_id: ++messageId, date: Math.floor(Date.now() / 1000), chat: { id: chat, type: "private" }, from: from(chat), text: SAID },
  });
  const replies = sent.slice(start);
  const card = replies.findLast((s) => s.reply_markup?.inline_keyboard?.length);
  return { replies, card };
}
async function telegramPresses(user: string, card: Sent) {
  const start = sent.length;
  const chat = CHAT[user];
  const button = card.reply_markup!.inline_keyboard!.flat()[0];
  await webhook(user, {
    callback_query: {
      id: String(updateId), chat_instance: "e2e", from: from(chat), data: button.callback_data,
      message: { message_id: messageId, date: Math.floor(Date.now() / 1000), chat: { id: chat, type: "private" }, text: card.text ?? "", reply_markup: card.reply_markup },
    },
  });
  return sent.slice(start);
}

// ---------- what the screens read ----------
async function screens() {
  const ours = `user_id=in.(${[SON, MUM, GIRL, UNCLE]})`;
  const txs = await db("GET", `zad_transactions?${ours}&select=user_id,amount,title,category,txn_kind,wallet,for_person&order=created_at`);
  const meds = await db("GET", `zad_pharmacy_items?${ours}&select=name,remaining_quantity&order=name`);
  const events = await db("GET", `zad_events?${ours}&select=user_id`);
  return { txs, meds, events: events.length };
}
const views = async () => ({
  money: await rpcAs(SON, "zad_view_money"),
  pharmacy: await rpcAs(MUM, "zad_view_pharmacy"),
  remote: await rpcAs(SON, "zad_view_remote_member", { p_subject: MUM }),
});
const qty = (s: Awaited<ReturnType<typeof screens>>, name: string) => Number(s.meds.find((m: any) => m.name === name)?.remaining_quantity);
// Ids and clock values differ between two runs of the same journey.
const stable = (v: unknown) =>
  JSON.stringify(v)
    .replace(/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/g, "<id>")
    .replace(/\d{4}-\d\d-\d\dT[\d:.+Z-]+/g, "<time>");

try {
  // (a) app
  await newHousehold();
  const turn = await appSays(SON);
  const proposal = turn.data?.proposals?.[0];
  check(proposal?.tool === "log_transaction", "app: the sentence comes back as a confirm card", turn);
  check((await screens()).txs.length === 0, "app: nothing written before the confirm");
  const done = await appConfirms(SON, proposal);
  const app = await screens();
  check(done.status === 200 && app.txs.length === 1 && Number(app.txs[0].amount) === 120 && app.txs[0].user_id === SON,
    "app: one 120 expense on the buyer", { done, app });
  check(qty(app, "دوا الضغط") === 34, "app: mum's medicine 4 -> 34", app.meds);
  const appViews = await views();

  // (b) the same confirm again
  const again = await appConfirms(SON, proposal);
  const afterTap = await screens();
  check(afterTap.txs.length === 1 && afterTap.events === app.events && qty(afterTap, "دوا الضغط") === 34,
    "app: double tap writes nothing twice", { again, afterTap });

  // (c) Telegram right after, same household
  const second = await telegramSays(SON);
  check(!!second.card, "telegram: the sentence comes back as a confirm card", second.replies);
  if (second.card) {
    const replies = await telegramPresses(SON, second.card);
    const both = await screens();
    check(both.txs.length === 1 && both.events === app.events && qty(both, "دوا الضغط") === 34,
      "telegram after app: the same purchase is not written twice", { replies, both });
  }

  // (d) Telegram alone gives what the app gave
  await newHousehold();
  const solo = await telegramSays(SON);
  check(!!solo.card && (await screens()).txs.length === 0, "telegram: card first, nothing written", solo.replies);
  if (solo.card) await telegramPresses(SON, solo.card);
  const tg = await screens();
  check(stable(tg.txs) === stable(app.txs), "same transaction from both channels", { app: app.txs, telegram: tg.txs });
  check(stable(tg.meds) === stable(app.meds), "same medicine counts from both channels", { app: app.meds, telegram: tg.meds });
  const tgViews = await views();
  for (const key of ["money", "pharmacy", "remote"] as const) {
    check(stable(tgViews[key]) === stable(appViews[key]), `same ${key} view from both channels`, { app: stable(appViews[key]), telegram: stable(tgViews[key]) });
  }

  // (e) child and ungranted adult
  await newHousehold();
  const forged = { tool: "log_transaction", input: PURCHASE };
  const girlTurn = await appSays(GIRL);
  check(!girlTurn.data?.proposals?.length, "child in the app: no confirm card", girlTurn);
  const girlForced = await appConfirms(GIRL, forged);
  const girlTg = await telegramSays(GIRL);
  if (girlTg.card) await telegramPresses(GIRL, girlTg.card);
  let now = await screens();
  check(now.txs.length === 0 && qty(now, "دوا الضغط") === 4, "child: nothing written by either channel or a forged confirm", { girlForced, now });

  await appSays(UNCLE);
  const uncleDone = await appConfirms(UNCLE, forged);
  const uncleTg = await telegramSays(UNCLE);
  if (uncleTg.card) await telegramPresses(UNCLE, uncleTg.card);
  now = await screens();
  check(qty(now, "دوا الضغط") === 4 && now.txs.every((t: any) => t.user_id === UNCLE),
    "ungranted adult: mum's medicine untouched by either channel", { uncleDone, now });

  const all = modelRequests.map((r) => r.body).join("\n");
  check(modelRequests.length > 0, "the model was really called");
  check(!all.includes("دوا سري"), "mum's private medicine is in no model request");
  check(!modelRequests.filter((r) => r.user === UNCLE || r.user === GIRL).some((r) => r.body.includes("جلوكوفاج")),
    "mum's medicines are in no request made for the child or the ungranted adult");
} catch (e) {
  check(false, "journey threw", String(e instanceof Error ? e.stack : e));
}

if (restErrors.length) console.log(`--- gateway 4xx (${restErrors.length})\n${[...new Set(restErrors)].join("\n")}`);
if (failures) console.log(`e2e: ${failures} checks failed`);
else console.log("e2e: all checks passed");
Deno.exit(failures ? 1 : 0);
