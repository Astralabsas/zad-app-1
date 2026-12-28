// The family every story plays with: five people made through the app's own doors, a scripted model, and one sentence at a time.
// The stories: family_problem_e2e.ts (the fridge), water_cut_e2e.ts and day_changes_e2e.ts. What is real and what is a stand-in: harness.ts.
import { as, brain, db, geminiReply, load, onModel, rpcAs, runInBackground, settle } from "./harness.ts";

// ---------- days ----------
const CAIRO = "Africa/Cairo";
const today = new Intl.DateTimeFormat("en-CA", { timeZone: CAIRO }).format(new Date());
export const plus = (n: number) => new Date(Date.parse(`${today}T12:00:00Z`) + n * 86_400_000).toISOString().slice(0, 10);
const NAMES = ["الأحد", "الاتنين", "التلات", "الأربع", "الخميس", "الجمعة", "السبت"];
export const dayName = (date: string) => NAMES[new Date(`${date}T12:00:00Z`).getUTCDay()];
/** The way the model writes a time: ISO with the customer's own offset. */
export const at = (date: string, time: string) => {
  const zone = new Intl.DateTimeFormat("en-US", { timeZone: CAIRO, timeZoneName: "longOffset" }).formatToParts(new Date(`${date}T12:00:00Z`));
  return `${date}T${time}:00${zone.find((p) => p.type === "timeZoneName")!.value.replace("GMT", "")}`;
};

// ---------- the model ----------
export type Answer = { text: string } | { tool: string; args: Record<string, unknown> } | "tool_use_failed";
let script: Answer[] = [];
let call = 0;
/** The arguments the model gives when the turn forces it to use one tool (tool_choice). */
let forced: Record<string, Record<string, unknown>> = {};
/** Every request a model got, and whose message it was for. */
export const asked: { who: string; host: string; body: string }[] = [];
let speaker = "";
/** Who speaks next, and what the model answers them. say() calls it; a Telegram message calls it itself. */
export function modelSays(who: Who, answers: Answer[], mustAnswer: typeof forced = {}) {
  speaker = who, script = answers, call = 0, forced = mustAnswer;
}
onModel((url, raw) => {
  asked.push({ who: speaker, host: url.hostname, body: raw });
  const body = JSON.parse(raw);
  const must: string | undefined = body.tool_choice?.function?.name ?? body.toolConfig?.functionCallingConfig?.allowedFunctionNames?.[0];
  // After the last recorded answer the model repeats itself: a rewrite asked by a guard gets the same mistake.
  const answer: Answer = must && forced[must] ? { tool: must, args: forced[must] } : script[call++] ?? script.at(-1) ?? { text: "تمام." };
  if (url.hostname === "generativelanguage.googleapis.com") {
    if (answer === "tool_use_failed") return Response.json({ error: { message: "unavailable" } }, { status: 503 });
    return geminiReply(url, "tool" in answer ? { functionCall: { name: answer.tool, args: answer.args } } : { text: answer.text });
  }
  if (answer === "tool_use_failed" && body.tools?.length) {
    return Response.json({ error: { message: "Failed to call a function. Please adjust your prompt.", type: "invalid_request_error", code: "tool_use_failed", failed_generation: "" } }, { status: 400 });
  }
  const said = answer === "tool_use_failed" ? { text: "تمام، ربنا يوفقك." } : answer; // asked again without tools
  const message = "tool" in said
    ? { role: "assistant", content: null, tool_calls: [{ id: `c${call}`, type: "function", function: { name: said.tool, arguments: JSON.stringify(said.args) } }] }
    : { role: "assistant", content: said.text };
  return Response.json({
    model: body.model,
    choices: [{ index: 0, message, finish_reason: "tool" in said ? "tool_calls" : "stop" }],
    usage: { prompt_tokens: 1, completion_tokens: 1, total_tokens: 2 },
  });
});

runInBackground();
await load(["zad-brain", "zad-telegram-bot"], {
  ZAD_PAID_KEY_1: "e2e-not-a-real-key", ZAD_API_KEY_1: "e2e-not-a-real-key", GROQ_API_KEY_1: "e2e-not-a-real-key",
});

// ---------- the family, made through the doors the app uses ----------
export type Who = "karim" | "hala" | "nadia" | "maryam" | "yousef";
export const PEOPLE: Record<Who, [alias: string, kind: string | null]> = {
  karim: ["كريم", null], hala: ["هالة", "spouse"], nadia: ["ماما نادية", "elder"], maryam: ["مريم", "relative"], yousef: ["يوسف", "child"],
};
export const ID = Object.fromEntries(Object.keys(PEOPLE).map((w) => [w, crypto.randomUUID()])) as Record<Who, string>;
export const HALA_CHAT = 7002;
export const door = (who: Who, kind: string, payload: unknown) =>
  rpcAs(ID[who], "zad_commit_my_intent", { p_kind: kind, p_client_event_id: `e2e:${crypto.randomUUID()}`, p_payload: payload });

export async function family() {
  await db("POST", "rpc/e2e_users", { p: Object.values(ID) });
  for (const who of Object.keys(PEOPLE) as Who[]) await door(who, "settings.market_set", { country: "EG", currency: "EGP" });
  const made = await rpcAs(ID.karim, "zad_create_family", { p_alias: PEOPLE.karim[0] });
  for (const [who, [alias, kind]] of Object.entries(PEOPLE) as [Who, [string, string | null]][]) {
    if (!kind) continue;
    const asked = await rpcAs(ID[who], "zad_join_family", { p_invite_code: made.invite_code, p_alias: alias });
    await rpcAs(ID.karim, "zad_family_join_decide", { p_request: asked.request_id, p_approve: true, p_kind: kind });
  }
  for (const [name, quantity] of [["لحمة مفرومة", 3], ["فراخ مجمدة", 5]]) {
    await door("hala", "inventory.added", { item_id: crypto.randomUUID(), item_name: name, quantity, category: "المجمدات" });
  }
  await as(ID.nadia, "POST", "zad_pharmacy_items", {
    id: crypto.randomUUID(), user_id: ID.nadia, name: "انسولين لانتوس", dosage: "٢٠ وحدة", dose_times: ["08:00", "20:00"],
    daily_dose_count: 2, remaining_quantity: 4, unit: "قلم", is_recurring: true,
  });
  await db("POST", "telegram_bindings", {
    user_id: ID.hala, chat_id: HALA_CHAT, binding_code: "e2e", code_expires_at: "2099-01-01T00:00:00Z",
    bound_at: "2026-01-01T00:00:00Z", country_asked_at: "2026-01-01T00:00:00Z",
  });
}

// ---------- one sentence ----------
type Reply = { reply: string; proposals: { tool: string; input: Record<string, unknown>; summary: string }[]; executed: { tool: string }[]; raw: unknown };
const history: Record<string, { role: string; text: string }[]> = {};
export const spoken: string[] = [];
export async function say(who: Who, text: string, answers: Answer[], mustAnswer: typeof forced = {}): Promise<Reply> {
  modelSays(who, answers, mustAnswer);
  await db("PATCH", "zad_turn_gate?user_id=not.is.null", { window_start: "2026-01-01T00:00:00Z" }); // people do not talk this fast
  const past = history[who] ??= [];
  const { data } = await brain(ID[who], {
    action: "agent_turn", message: text, language: "ar", voice_mode: false, request_id: crypto.randomUUID(), history: past.slice(-8),
  });
  await settle();
  const reply = String(data?.reply ?? "");
  if (reply) past.push({ role: "user", text }, { role: "assistant", text: reply });
  spoken.push(reply);
  console.log(`\n[${PEOPLE[who][0]}] ${text}\n[زاد] ${reply || JSON.stringify(data)}`);
  for (const p of data?.proposals ?? []) console.log(`   كارت: ${p.summary}`);
  for (const e of data?.executed ?? []) console.log(`   نفّذ: ${e.tool}: ${e.summary}`);
  return { reply, proposals: data?.proposals ?? [], executed: data?.executed ?? [], raw: data };
}
export async function press(who: Who, p: Reply["proposals"][number]): Promise<string> {
  const { data } = await brain(ID[who], { action: "agent_confirm", tool: p.tool, input: p.input, source: "confirm", language: "ar" });
  await settle();
  console.log(`[${PEOPLE[who][0]} ضغط «${p.summary}»] ${data?.summary ?? JSON.stringify(data)}`);
  return String(data?.summary ?? "");
}
export const local = (iso: string) =>
  new Intl.DateTimeFormat("sv-SE", { timeZone: CAIRO, dateStyle: "short", timeStyle: "short" }).format(new Date(iso));
export const appointments = async (who: Who) =>
  (await db("GET", `zad_appointments?user_id=eq.${ID[who]}&status=neq.cancelled&select=title,starts_at&order=starts_at`))
    .map((a: { title: string; starts_at: string }) => ({ title: a.title, at: local(a.starts_at) }));
