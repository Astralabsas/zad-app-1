// The day changes and nobody asks Zad: a plan is agreed, then an appointment moves, the one who took it becomes busy, it is
// cancelled, and the money runs short. After its hour passes Zad asks «حصل؟». The production schema and the production code; only
// the clock is ours, so a whole day takes seconds. The stage and its stand-ins: family_stage.ts, harness.ts.
import { createClient } from "jsr:@supabase/supabase-js@2";
import { asked, at, door, family, ID, plus, say, type Who } from "./family_stage.ts";
import { BASE, check, db, finish } from "./harness.ts";

// After the stage has set the environment these modules read as they load.
const { runAskHappened } = await import("../../functions/zad-brain/askHappened.ts");
const { runDayChange } = await import("../../functions/zad-brain/dayChange.ts");

const TOMORROW = plus(1), YESTERDAY = plus(-1);
const sb = createClient(BASE, Deno.env.get("E2E_KEY")!, { auth: { persistSession: false } });
const pushed: { to: string; text: string }[] = [];
const deps = {
  push: (to: string, _title: string, text: string) => (pushed.push({ to, text }), Promise.resolve("sent" as const)),
  word: (_: string, text: string) => Promise.resolve(text),
};
/** What Zad said by itself in one run, and to whom. */
async function heard(run: () => Promise<number>) {
  const from = pushed.length;
  await run();
  return pushed.slice(from).map((p) => (console.log(`[زاد من نفسه] ${p.text}`), p));
}
const morning = (time = "09:00") => heard(() => runDayChange(sb, [ID.karim], { ...deps, nowMs: Date.parse(at(TOMORROW, time)) }));

async function appointment(who: Who, title: string, kind: string, starts_at: string, cost?: number) {
  const id = crypto.randomUUID();
  await db("POST", "zad_appointments", { id, user_id: ID[who], title, kind, starts_at, ...(cost && { expected_cost: cost }) });
  return { id, title, start: starts_at, end: new Date(Date.parse(starts_at) + 3_600_000).toISOString() };
}
/** Karim's plan, agreed by [who]: the row plan_family_day writes, after their yes. */
async function agreed(who: Who, day: string, tasks: Awaited<ReturnType<typeof appointment>>[]) {
  const [me] = await db("GET", `family_members?user_id=eq.${ID.karim}&select=family_id`);
  const id = crypto.randomUUID();
  await db("POST", "zad_agent_handoffs", {
    id, family_id: me.family_id, from_user_id: ID.karim, to_user_id: ID[who], handoff_kind: "errand", status: "accepted",
    payload: { day, plan_key: `e2e-${id}`, tasks },
  });
  return id;
}
const MODEL = "كلام الموديل اللي مالوش لازمة";

try {
  await family();
  await door("karim", "money.limit_set", { amount: 1000 });
  await db("PATCH", `zad_users?id=eq.${ID.karim}`, { cycle_start_day: Math.min(28, Number(plus(0).slice(8))) }); // tomorrow is in this cycle
  await db("PATCH", `zad_users?id=in.(${ID.maryam},${ID.hala})`, { share_rest_times: true });

  const gym = await appointment("karim", "تمرين يوسف", "family", at(TOMORROW, "17:00"), 300);
  const doctor = await appointment("karim", "دكتور ماما", "medical", at(TOMORROW, "11:00"), 400);
  await agreed("maryam", TOMORROW, [gym, doctor]);
  check((await morning()).length === 0, "nothing changed and the money covers it: Zad is silent");

  // 1. it moved
  await db("PATCH", `zad_appointments?id=eq.${gym.id}`, { starts_at: at(TOMORROW, "19:00") });
  let told = await morning();
  check(told.length === 1 && told[0].to === ID.karim && /تمرين يوسف/.test(told[0].text) && /7:00|٧/.test(told[0].text) && /مريم/.test(told[0].text),
    "moved: only the one who asked hears it, with the new hour and an offer", told);
  check((await morning()).length === 0, "and once");
  const before = asked.length;
  let r = await say("karim", "آه", [{ text: MODEL }]);
  check(/مريم/.test(r.reply) && !r.reply.includes(MODEL) && asked.length === before, "«آه» tells Maryam without a model", r.reply);

  // 2. the one who took it is busy now
  await appointment("maryam", "كشف خاص بمريم", "personal", at(TOMORROW, "19:00"));
  told = await morning();
  check(told.length === 1 && /مش مناسب|مابقاش مناسب/.test(told[0].text) && /مريم/.test(told[0].text), "busy: the hour no longer suits her", told);
  check(!/كشف/.test(told.map((t) => t.text).join()), "and why stays hers", told);

  // 3. it was cancelled
  await db("PATCH", `zad_appointments?id=eq.${gym.id}`, { status: "cancelled" });
  told = await morning();
  check(told.length === 1 && /تمرين يوسف.*اتلغى/.test(told[0].text), "cancelled: said", told);
  check((await morning()).length === 0, "and once");

  // 4. the money ran short: 1000 - 800 leaves 200 for a doctor of 400
  await door("karim", "money.logged", { amount: 800, title: "صيانة", txn_kind: "expense", wallet: "cash", category: "أخرى", source_type: "manual" });
  told = await morning();
  check(told.length === 1 && /محتاجة 400/.test(told[0].text) && /200/.test(told[0].text) && /ناقص 200/.test(told[0].text), "short by 200, in numbers", told);
  check(/مايتأجلش/.test(told[0]?.text ?? "") && !/نأجل/.test(told[0]?.text ?? ""), "the doctor is not put off", told);
  check((await morning()).length === 0, "and once");
  check(pushed.every((p) => p.to === ID.karim), "nobody else heard any of it", pushed);

  // 5. the hour passed and nobody said how it went
  const visit = await appointment("karim", "استلام الغسالة", "errand", at(YESTERDAY, "11:00"));
  const part = await agreed("maryam", YESTERDAY, [visit]);
  await say("karim", "اسأل هالة: تقدري تجيبي العيش النهارده؟", [{ text: MODEL }]);
  await say("hala", "حاضر", [{ text: MODEL }]);
  const [ask] = await db("GET", `zad_agent_handoffs?from_user_id=eq.${ID.karim}&to_user_id=eq.${ID.hala}&handoff_kind=eq.agent_ask&select=id,status,payload`);
  check(!!ask && ask.status === "done", "Hala agreed in the chat", ask);
  await db("PATCH", `zad_agent_handoffs?id=eq.${ask?.id}`, { created_at: at(YESTERDAY, "08:00"), done_at: at(YESTERDAY, "08:05") });

  const noon = () => heard(() => runAskHappened(sb, deps, new Date(at(YESTERDAY, "14:00"))));
  told = await noon();
  const to = (who: Who) => told.filter((t) => t.to === ID[who]).map((t) => t.text);
  check(to("maryam").length === 1 && /استلام الغسالة.*حصل؟$/.test(to("maryam")[0]), "the one who took the errand is asked «حصل؟»", told);
  check(to("hala").length === 1 && /العيش.*حصل؟$/.test(to("hala")[0]), "and the one who said yes in the chat", told);
  check(to("karim").length === 0 && told.length === 2, "nobody else is", told);
  check((await noon()).length === 0, "each of them once");

  const models = asked.length;
  r = await say("maryam", "آه", [{ text: MODEL }]);
  check(!r.reply.includes(MODEL), "her «آه» is read without a model", r.reply);
  const [closed] = await db("GET", `zad_agent_handoffs?id=eq.${part}&select=done_at`);
  check(!!closed.done_at, "and closes her part", closed);
  r = await say("hala", "آه", [{ text: MODEL }]);
  check(!r.reply.includes(MODEL) && asked.length === models, "so is Hala's", r.reply);
  const [bread] = await db("GET", `zad_agent_handoffs?id=eq.${ask?.id}&select=payload`);
  check(bread?.payload.notes?.length === 1, "and the bread is written down as done", bread);
  r = await say("karim", "إيه اللي فاضل؟", [{ text: MODEL }]);
  check(!/فاضل[^\n]*:[^]*العيش/.test(r.reply), "so it is not left any more", r.reply);
} catch (e) {
  check(false, "the story threw", String(e instanceof Error ? e.stack : e));
}
finish();
