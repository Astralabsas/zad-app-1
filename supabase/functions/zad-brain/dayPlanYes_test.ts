import { assert, assertEquals } from "jsr:@std/assert@1";
import { askedBeforeReply, dayPlanYes } from "./dayPlanYes.ts";
import { execFamilyDay } from "./familyDayTool.ts";
import { DAD, day, family } from "./familyDayFixture.ts";
import { familyQuestionTurn, type FamilyTurnPort } from "./familyQuestionTurn.ts";
import { freshContext } from "./validators.ts";

Deno.env.set("ZAD_FAMILY_MESH", "1");
const ASK = "رتبلي يوم بكرة، أنا في الشغل";
const talk = [{ role: "user" as const, text: ASK }, { role: "assistant" as const, text: "دي الخطة، أبعت لكل واحد جزؤه؟" }];
const house = { appts: [{ id: "a1", title: "دكتور ماما", kind: "medical", starts_at: `${day}T15:00:00+02:00`, user_id: DAD, status: "upcoming", for_person: "ماما" }] };

/** The plan turn: what index.ts stores on the chat run. */
async function planned(after = ASK) {
  const runs: Record<string, unknown>[] = [];
  const h = family({ ...house, runs });
  let key = "", options = 0;
  await execFamilyDay(h.sb, DAD, { day, action: "plan" }, undefined, h.port, h.act, (d) => (key = d.listKey, options = d.options.length));
  assertEquals(options, 1);
  runs.push({ user_id: DAD, trigger: "chat", started_at: new Date().toISOString(), prompt_sizes: { day_plan: { day, plan_key: key, after } } });
  const yes = (said: string, history = talk) => dayPlanYes(h.sb, DAD, history, { ...freshContext(DAD), said }, h.act, h.port);
  return { h, runs, yes };
}

Deno.test("«موافقة، ابعتلهم» sends the stored plan and says to whom", async () => {
  const { h, yes } = await planned();
  const reply = await yes("موافقة، ابعتلهم");
  assert(reply?.includes("ماما"), String(reply));
  assertEquals(h.sentTo().length, 1);
});

Deno.test("no send: not a yes, a yes with a change, another offer since, an old or a changed plan", async () => {
  for (const said of ["لا مش موافقة", "موافق بس خليها الساعة ٥", "تمام؟", "ابعتلهم بكرة"]) {
    const { h, yes } = await planned();
    assertEquals(await yes(said), null, said);
    assertEquals(h.sentTo(), []);
  }
  const later = await planned();
  assertEquals(await later.yes("موافقة", [...talk, { role: "user", text: "فاضل إيه؟" }, { role: "assistant", text: "أضيف لبن؟" }]), null);
  const old = await planned();
  old.runs[0].started_at = new Date(Date.now() - 31 * 60_000).toISOString();
  assertEquals(await old.yes("موافقة"), null);
  const changed = await planned();
  (changed.runs[0].prompt_sizes as { day_plan: { plan_key: string } }).day_plan.plan_key = "stale";
  assertEquals(await changed.yes("موافقة"), null);
  assertEquals([later.h, old.h, changed.h].flatMap((x) => x.sentTo()), []);
});

Deno.test("familyQuestionTurn leaves «موافقة، ابعتلهم» after a plan to the day-plan path", async () => {
  const me = { userId: DAD, memberId: "m", familyId: "fam", alias: "بابا", role: "admin", chatId: null };
  const port = {
    relay: () => Promise.reject(new Error("must not send")),
    who: { sender: () => Promise.resolve(me), partners: () => Promise.resolve([{ ...me, userId: "mom", alias: "ماما", role: "member" }]) },
    withoutAccount: () => Promise.resolve([]),
    asks: { freeRows: () => Promise.resolve([]) },
    lastSaid: () => Promise.resolve(null),
  } as unknown as FamilyTurnPort;
  assertEquals(await familyQuestionTurn(DAD, { said: "موافقة، ابعتلهم", last: talk[1].text, quoted: null, open: [] }, port), null);
  assertEquals(askedBeforeReply(talk), ASK);
  const index = await Deno.readTextFile(new URL("index.ts", import.meta.url));
  assert(index.indexOf("await familyQuestionTurn(") < index.indexOf("await dayPlanYes("));
  assert(index.indexOf("await dayPlanYes(") < index.indexOf("const overFreeQuota ="));
});
