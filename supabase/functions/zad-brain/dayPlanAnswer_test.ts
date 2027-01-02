import { assert, assertEquals } from "jsr:@std/assert@1";
import { inDialect } from "../_shared/gulfWording.ts";
import { type AskedPart, clearAnswerOf, todayParts, type TodayPart, WHICH_CANT_WORDS, WHICH_DONE_WORDS } from "./askHappened.ts";
import { dayPlanAnswer } from "./dayPlanCard.ts";
import { familyReport } from "./familyReport.ts";
import type { FamilyTurnPort } from "./familyQuestionTurn.ts";

// The RPC's own rule (20261234280000_task_answer.sql): only the caller's errand with a plan_key.
function sb(owner: Record<string, string>) {
  const calls: unknown[] = [];
  return {
    calls,
    // deno-lint-ignore no-explicit-any
    client: { rpc: (_fn: string, a: any) => {
      calls.push(a);
      const data = owner[a.p_handoff] === a.p_user ? { ok: true, status: a.p_answer === "done" ? "done" : "declined" } : { ok: false, reason: "not_found" };
      return Promise.resolve({ data, error: null });
    } } as any,
  };
}

Deno.test("day_plan_answer: own part, someone else's, unknown, bad answer", async () => {
  const s = sb({ h1: "me", h2: "other" });
  assertEquals(await dayPlanAnswer(s.client, "me", { handoff_id: "h1", answer: "done" }), { ok: true, status: "done", confirmed: true });
  assertEquals(await dayPlanAnswer(s.client, "me", { handoff_id: "h1", answer: "cant" }), { ok: true, status: "declined", confirmed: false });
  // A user id in the body changes nothing: the caller's is the one sent.
  const body = { handoff_id: "h2", answer: "done", user_id: "other" };
  assertEquals(await dayPlanAnswer(s.client, "me", body), { ok: false, error: "not_found" });
  assertEquals((s.calls.at(-1) as { p_user: string }).p_user, "me");
  assertEquals(await dayPlanAnswer(s.client, "me", { handoff_id: "nope", answer: "done" }), { ok: false, error: "not_found" });
  const before = s.calls.length;
  for (const answer of ["partial", "yes", undefined]) {
    assertEquals(await dayPlanAnswer(s.client, "me", { handoff_id: "h1", answer }), { ok: false, error: "invalid_input" });
  }
  assertEquals(s.calls.length, before);
});

const bread: TodayPart = { id: "h1", from_user_id: "a", to_user_id: "b", label: "العيش", what: "«العيش»" };
const tailor: TodayPart = { id: "h2", from_user_id: "a", to_user_id: "b", label: "الخياط", what: "ميعاد «الخياط»" };

async function turn(said: string, parts: TodayPart[], last = "") {
  const wrote: string[] = [], heard: string[] = [];
  const port = {
    lastSaid: () => Promise.resolve({ text: last }),
    happened: {
      mine: () => Promise.resolve({ parts: [], appts: [], timeZone: "Africa/Cairo", names: {} }),
      answer: (id: string, a: string) => (wrote.push(`${id}:${a}`), Promise.resolve(true)),
      today: () => Promise.resolve({ parts, names: { a: "سارة" } }),
    },
    who: { sender: () => Promise.resolve(null) },
    asks: { notify: (to: string, _t: string, body: string) => (heard.push(`${to}: ${body}`), Promise.resolve()) },
  } as unknown as FamilyTurnPort;
  return { out: await familyReport("b", said, port), wrote, heard };
}

Deno.test("one open part and «خلصت»: done, and the asker hears", async () => {
  for (const said of ["خلصت", "خلصت، جبت العيش", "خلاص خلصته"]) {
    const { out, wrote, heard } = await turn(said, [bread]);
    assertEquals([wrote, heard, out?.whole, out?.reply], [["h1:done"], ["a: «العيش»: خلصت."], true, "تمام، بلّغت سارة."], said);
  }
  assertEquals((await turn("ما قدرتش", [bread])).wrote, ["h1:cant"]);
});

Deno.test("two open parts: asked which, and the name answers it", async () => {
  const first = await turn("خلصت", [bread, tailor]);
  assertEquals([first.wrote, first.out?.reply], [[], `${WHICH_DONE_WORDS} «العيش» أو «الخياط»`]);
  const second = await turn("الخياط", [bread, tailor], inDialect(first.out!.reply, "SA"));
  assertEquals(second.wrote, ["h2:done"]);
  assertEquals((await turn("العيش", [bread, tailor], `${WHICH_CANT_WORDS} «العيش» أو «الخياط»`)).wrote, ["h1:cant"]);
  assertEquals((await turn("الخياط", [bread, tailor])).wrote, []);
});

Deno.test("no open part, or not a clear answer: the turn goes on", async () => {
  assertEquals((await turn("خلصت", [])).out, null);
  for (const said of ["آه", "تم", "حصل", "خلصت الفلوس", "خلصت؟", "خلصت، بس الخياط مقفل", "خلصت، جبت العيش بس", "لسه", "العيش خلص"]) {
    assertEquals(clearAnswerOf(said), null, said);
    const { out, wrote } = await turn(said, [bread]);
    assertEquals([out, wrote], [null, []], said);
  }
  // A «حصل؟» about something else is what «خلصت» answers.
  assertEquals((await turn("خلصت", [bread], "ميعاد «البنك» كان الساعة 3. حصل؟")).wrote, []);
});

Deno.test("todayParts: a part with no appointment is named by its lines, a private one only «الميعاد»", () => {
  const part = (payload: unknown) => ({ id: "h", from_user_id: "a", to_user_id: "b", status: "done", done_at: null, payload }) as unknown as AskedPart;
  assertEquals(todayParts([part({ message: "خطة يوم 2027-01-02:\n- يتشتري: العيش" })], [])[0].label, "يتشتري: العيش");
  const secret = todayParts([part({ tasks: [{ id: "t", title: "الدكتور" }] })], [{ id: "t", title: "الدكتور", kind: "private" } as never])[0];
  assertEquals([secret.label, secret.what], ["الميعاد", "الميعاد"]);
  assert(!JSON.stringify(secret).includes("الدكتور"));
});
