// Who did what, joined: somebody at home says it, the rows and the notices change, and «وش صار» reads them. Made-up families, tables in memory.
import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import type { AskRow } from "./execAgentAsk.ts";
import { chatDue } from "./askHappened.ts";
import { familyReport } from "./familyReport.ts";
import { type FamilyTurnPort, familyQuestionTurn } from "./familyQuestionTurn.ts";
import { buySteps, loadPlan, planQuestion, planQuestionAbout, planText } from "./openPlan.ts";
import { oneTrip } from "./oneTrip.ts";

const NOW = Date.parse("2026-12-27T10:00:00Z");
function home(people: string[], asker: string, asks: Array<[string, string, string?]>, kids: string[] = []) {
  let now = NOW;
  const rows: AskRow[] = asks.map(([to, question, answer], i) => ({
    id: `r${i + 1}`, status: answer ? "done" : "delivered", from_user_id: asker, to_user_id: to, family_id: "f", created_at: new Date(NOW - 60_000 * (9 - i)).toISOString(),
    done_at: answer ? new Date(NOW).toISOString() : null, payload: { free: true, question, answer, from_alias: asker, to_alias: to },
  }));
  const news: Array<{ to: string; title: string; body: string }> = [];
  const port = (me: string) => ({
    relay: () => Promise.reject(new Error("nothing is sent here")),
    who: {
      sender: () => Promise.resolve({ memberId: me, familyId: "f", alias: me }),
      partners: () => Promise.resolve(people.filter((p) => p !== me).map((p) => ({ userId: p, memberId: p, alias: p, role: "member", chatId: null }))),
    },
    withoutAccount: () => Promise.resolve([]), lastSaid: () => Promise.resolve(null),
    asks: {
      scope: () => Promise.resolve({ members: people.map((p) => ({ id: p, alias: p, minor: kids.includes(p) })), degraded: false }),
      freeRows: (side: "family_id" | "to_user_id" | "from_user_id", id: string) => Promise.resolve(rows.filter((r) => r[side] === id).toReversed()),
      insert: (row: Omit<AskRow, "id" | "created_at">) => {
        rows.push({ ...row, id: `r${rows.length + 1}`, created_at: new Date(now).toISOString() } as AskRow);
        return Promise.resolve(null);
      },
      settle: (id: string, from: string, status: string, payload: AskRow["payload"]) => {
        const row = rows.find((r) => r.id === id && r.status === from);
        if (row) Object.assign(row, { status, payload });
        return Promise.resolve(!!row);
      },
      notify: (to: string, title: string, body: string) => (news.push({ to, title, body }), Promise.resolve()),
    },
  }) as unknown as FamilyTurnPort;
  /** The tables loadPlan reads: money, and nothing else at home. */
  const plan = async (me: string, cash: number, booked: Array<{ user_id: string; amount: number }> = [], counted = true) => {
    const sb = {
      rpc: (fn: string) => Promise.resolve({ data: fn === "zad_cash_balance" ? cash : null, error: null }),
      from: (table: string) => {
        let cols = "", mine = true;
        const answer = () => {
          if (table === "zad_users") return { currency: "SAR" };
          if (table === "family_members") return people.map((p) => ({ id: p, user_id: p, family_id: "f", alias: p, is_home: true, role: "member" }));
          if (table !== "zad_transactions") return [];
          if (cols === "created_at") return counted ? [{ created_at: new Date(NOW - 5 * 60_000).toISOString() }] : [];
          return mine ? [] : booked.map((b) => ({ ...b, created_at: new Date(now + 60_000).toISOString() }));
        };
        const chain: Record<string, unknown> = new Proxy({}, {
          get: (_, k) => k === "then" ? (ok: (v: unknown) => void) => ok({ data: answer(), error: null })
            : (...a: unknown[]) => (k === "select" && (cols = String(a[0])), k === "in" && (mine = false), k === "maybeSingle" ? Promise.resolve({ data: table === "zad_users" ? answer() : { id: me, user_id: me, family_id: "f", alias: me }, error: null }) : chain),
        });
        return chain;
      },
    } as unknown as SupabaseClient;
    const p = await loadPlan(sb, me, { tz: "Asia/Riyadh", day: null, asks: rows.filter((r) => r.from_user_id === me || r.to_user_id === me), nowMs: now + 120_000 });
    return p && planText({ day: null, money: true }, p, "2026-12-27");
  };
  return { rows, news, port, plan, say: (me: string, said: string) => familyReport(me, said, port(me), now += 60_000) };
}

const GUESTS = ["أم فهد", "فهد", "أبو فهد", "نورة"];
const guests = () => home(GUESTS, "أم فهد", [["فهد", "تقدر تجيب التمر والحلا وتمر الخياط تاخذ الثياب؟"], ["أبو فهد", "تقدر تكلم فني مكيف المجلس؟"]]);

Deno.test("part of it done: that part closes, the rest stays asked, the asker hears both, and the money is only a card", async () => {
  const h = guests(), r = await h.say("فهد", "ابشري شريت التمر والحلا ودفعت ٣٦٠ ريال بس يوم مريت الخياط كان مقفل للصلاة ما استلمت الثياب");
  assertEquals([r?.whole, r?.spent], [true, { amount: 360, title: "التمر والحلا" }]);
  assertEquals(h.rows.map((x) => x.status), ["delivered", "delivered"]);
  assertEquals(h.news.map((n) => n.to), ["أم فهد"]);
  for (const s of ["شريت التمر والحلا", "360 ريال", "مقفل", "لسه فاضل: «تمر الخياط تاخذ الثياب»"]) assertStringIncludes(h.news[0].body, s);
  assertStringIncludes(r!.reply, "بلّغت أم فهد");
});

Deno.test("done by somebody nobody asked: it closes, who was asked is told not to go, and the plan says what is left", async () => {
  const h = guests();
  await h.say("فهد", "شريت التمر والحلا ودفعت ٣٦٠ ريال بس الخياط كان مقفل ما استلمت الثياب");
  const r = await h.say("نورة", "انا مريت الخياط الصبح بدري قبل الصلاة واستلمت الثياب كلها ودفعت ٢٤٠ ريال");
  assertEquals(h.rows[0].status, "done");
  assertEquals(h.news.slice(1).map((n) => n.to), ["أم فهد", "فهد"]);
  assertStringIncludes(h.news[2].body, "مفيش داعي تعملها تاني");
  assert(!r!.reply.includes("مكيف"), "who was not asked hears no more of the plan");
  assertEquals(r?.spent?.amount, 240);

  const text = (await h.plan("أم فهد", 1800, [{ user_id: "فهد", amount: 360 }]))!;
  assert(text.indexOf("شريت التمر") > 0 && text.indexOf("شريت التمر") < text.indexOf("لسه فاضل:"), text);
  assert(text.split("لسه فاضل:")[1].includes("مكيف المجلس") && !text.split("لسه فاضل:")[1].includes("الثياب"), text);
  // Only what فهد confirmed is taken off; what نورة said is shown as said.
  assertStringIncludes(text, "معاكم 1,800 ريال، اتدفع 360 ريال (فهد 360 ريال)، فاضل 1,440 ريال.");
  assertStringIncludes(text, "ولسه مااتأكدش: نورة 240 ريال. لو اتأكد يبقى فاضل 1,200 ريال.");
  assertStringIncludes((await h.plan("أم فهد", 1800, [], false))!, "معاك كاش 1,800 ريال");
});

Deno.test("medicine nobody can get is said at once; bought by another it is not asked for again", async () => {
  const h = home(["أم بدر", "بدر", "عزوز"], "أم بدر", [["بدر", "اليوم لازم نخلص شغلتين: إبر أنسولين بو بدر قبل الغدا الساعة ١ ودفتر السيارة اللي يخلص اليوم، تقدر تخلصهم؟"]]);
  await h.say("بدر", "خلصت الفحص الفني وجددت الدفتر ودفعت ٣٥ دينار بس الشارع زحمة وما يمديني اوصل المستوصف قبل لا يصكرونه");
  assertStringIncludes(h.news[0].body, "مايتأجلش");
  await h.say("عزوز", "توني اتذكرت اقول لكم انا شريت علبة إبر أنسولين احتياط امس ب ٢٨ دينار وحطيتها بحافظة الدوا");
  assert(!h.news.at(-1)!.body.includes("محتاج") && !h.news.filter((n) => n.to === "أم بدر").at(-1)!.body.includes("محتاج"), JSON.stringify(h.news));
});

Deno.test("what was bought leaves the shopping list under the name it was asked by, and nothing else does", async () => {
  const people = ["أم بدر", "بدر", "عزوز"], list = ["إبر أنسولين بو بدر", "لبن", "الحلا", "التمر"];
  const ticked = async (question: string, who: string, said: string) => {
    const r = await home(people, "أم بدر", [["بدر", question]]).say(who, said);
    return buySteps(r?.did.join("، ") ?? "", list).map((s) => s.input.item_name);
  };
  const insulin = "اليوم لازم نخلص شغلتين: إبر أنسولين بو بدر قبل الغدا الساعة ١ ودفتر السيارة اللي يخلص اليوم، تقدر تخلصهم؟";
  assertEquals(await ticked(insulin, "عزوز", "توني اتذكرت انا شريت علبة إبر أنسولين احتياط امس ب ٢٨ دينار"), ["إبر أنسولين بو بدر"]);
  assertEquals(await ticked(insulin, "بدر", "خلصت وجددت دفتر السيارة ودفعت ٣٥ دينار"), []);
  assertEquals(await ticked("تقدر تجيب التمر والحلا؟", "بدر", "شريت التمر بس الحلا ما لقيته"), ["التمر"]);
});

Deno.test("a reason stays with them, saying it twice tells once, and a child closes only what they were asked", async () => {
  const h = home(["هالة", "كريم", "يوسف"], "هالة", [["كريم", "تقدر تجيب عيش ولبن؟"]], ["يوسف"]);
  assertEquals(await h.say("يوسف", "انا جبت العيش واللبن"), null);
  await h.say("كريم", "جبت اللبن بس العيش لا عشان تعبان");
  await h.say("كريم", "جبت اللبن بس العيش لا عشان تعبان");
  assertEquals(h.news.length, 1);
  assert(!/تعبان/.test(JSON.stringify([h.news, h.rows])));
});

Deno.test("another request in the message goes on to its answer, and a plain answer is still an answer", async () => {
  const h = home(["هالة", "كريم"], "هالة", [["كريم", "تقدر تجيب عيش؟"]]);
  assertEquals(await h.say("كريم", "هجيب عيش وانا جاي"), null);
  assertEquals((await h.say("كريم", "جبت العيش. فكرني اكلم المحل بكرة"))?.whole, false);
  assertEquals((await h.say("كريم", "جبت العيش بدري. إيه خطة بكرة؟"))?.whole, false);
  assertEquals(await h.say("كريم", "النهارده يوم طويل"), null);
  assertEquals(await familyQuestionTurn("هالة", { said: "كريم رد عليك؟", last: "", quoted: null, open: [] }, h.port("هالة"), NOW) === null, false);
});

Deno.test("the plan is asked about by the name of what was asked, and other questions are not it", () => {
  const { rows } = guests();
  for (const s of [
    "طمني الحين خلصنا كل شي وكم باقي من ال١٦٠ دينار", "طمني كده ايه اللي خلص وايه اللي فاضل قبل ٦ المغرب ومعانا كام", "زين الحينه شو الخطة الجديدة وكم بقى من البيزات",
  ]) assert(planQuestion(s)?.money, s);
  assertEquals(planQuestionAbout("وش صار على الثياب والمكيف وكم باقي من ال١٨٠٠", rows), { day: null, money: true });
  for (const s of ["وش صار", "ايه اللي حصل في الماتش", "وش صار على العقد مع الشركة", "فاضل إيه من المرتب", "ايه اللي حصل للمكيف في الشغل", "كم باقي على رمضان"]) assertEquals(planQuestionAbout(s, rows), null, s);
});

Deno.test("refused then taken over: asker told, refuser not, plan and who-question name the new person, then closing works", async () => {
  const h = home(["منى", "وليد", "سما"], "منى", [["وليد", "تقدر تجيب النظارة من المحل؟", "لا مش هقدر"]]);
  const r = await h.say("سما", "خلاص أنا هجيبه بدل وليد");
  assert(r);
  assertEquals([r.whole, r.spent, r.did], [true, null, []]);
  assertStringIncludes(r.reply, "بقت عليك، وبلّغت منى");
  // Asker told once, refuser not told.
  assertEquals(h.news.map((n) => n.to), ["منى"]);
  assertStringIncludes(h.news[0].body, "بقت على سما");
  // Old row keeps its original answer; new row inserted for سما with «أيوه».
  assertEquals(h.rows.length, 2);
  assertEquals(h.rows[0].payload.answer, "لا مش هقدر");
  assertEquals([h.rows[1].from_user_id, h.rows[1].to_user_id, h.rows[1].status, h.rows[1].payload.answer], ["منى", "سما", "done", "أيوه"]);

  // Plan shows it under مترتب and not محتاج حد تاني.
  const text = (await h.plan("منى", 0))!;
  assertStringIncludes(text, "مترتب:");
  assertStringIncludes(text.split("مترتب:")[1], "سما");
  assert(!text.includes("محتاج حد تاني"), text);

  // «مين هيجيب النظارة؟» names سما and not وليد.
  const who = await familyQuestionTurn("منى", { said: "مين هيجيب النظارة؟", last: "", quoted: null, open: [] }, h.port("منى"), NOW + 180_000);
  assert(who);
  assertStringIncludes(who.reply, "سما");
  assert(!who.reply.includes("وليد"), who.reply);

  // سما then says she did it: it closes and منى is told.
  const done = await h.say("سما", "جبت النظارة من المحل");
  assert(done);
  assertEquals(h.news.at(-1)?.to, "منى");
  assertStringIncludes(h.news.at(-1)!.body, "جبت النظارة");
  assertEquals(await h.plan("منى", 0) && !(await h.plan("منى", 0))!.includes("لسه فاضل:"), true);
});

Deno.test("taken over from somebody who said yes tells them not to do it", async () => {
  const h = home(["منى", "طلال", "عنود"], "منى", [["طلال", "تقدر تستلم الطرد من البريد؟", "تمام"]]);
  const r = await h.say("عنود", "ما عليكم أنا بمر عليه بدال طلال");
  assert(r);
  assertEquals(h.news.map((n) => n.to), ["منى", "طلال"]);
  assertStringIncludes(h.news[1].body, "بقت على عنود، ومفيش داعي تعملها");
});

Deno.test("two parts and one taken: the other stays with the first person, and the day word carries over", async () => {
  const h = home(["منى", "وليد", "سما"], "منى", [["وليد", "تقدر تجيب البطارية وتستلم المفتاح بكرة؟"]]);
  const r = await h.say("سما", "خلاص أنا هجيب البطارية بدل وليد");
  assert(r);
  // Old row stays delivered because the other part still waits on وليد.
  assertEquals(h.rows[0].status, "delivered");
  assertEquals(h.rows.length, 2);
  assertStringIncludes(h.rows[1].payload.question ?? "", "بكرة");
  assertEquals(h.news.map((n) => n.to), ["منى", "وليد"]);
  assertStringIncludes(h.news[0].body, "بقت على سما");
  assertStringIncludes(h.news[0].body, "المفتاح");
  assertStringIncludes(h.news[1].body, "البطارية");
});

Deno.test("two open jobs with nothing named returns null", async () => {
  const h = home(["منى", "وليد", "طلال", "سما"], "منى", [["وليد", "تقدر تجيب البطارية؟"], ["طلال", "تقدر تستلم الطرد؟"]]);
  assertEquals(await h.say("سما", "خليها عليا"), null);
  assertEquals(h.rows.length, 2);
  assertEquals(h.news.length, 0);
});

Deno.test("asker takes it over: no insert, plan says عليك, and chatDue skips it", async () => {
  const h = home(["منى", "وليد"], "منى", [["وليد", "تقدر تجيب النظارة من المحل؟", "لا مش هقدر"]]);
  const r = await h.say("منى", "خليها عليا");
  assert(r);
  assertEquals(h.rows.length, 1);
  assertEquals(h.news.length, 0);
  assertStringIncludes(r.reply, "بقت عليك.");
  assert(!r.reply.includes("بلّغت"), r.reply);
  const text = (await h.plan("منى", 0))!;
  assertStringIncludes(text, "«تجيب النظارة من المحل»: عليك");
  assert(!text.includes("محتاج حد تاني"), text);
  assertEquals(chatDue(h.rows, ["منى", "وليد"], NOW + 6 * 3_600_000), []);
});

Deno.test("compound message reports one job done and takes another over", async () => {
  const h = home(["منى", "وليد", "طلال", "سما"], "منى", [["وليد", "تقدر تجيب البطارية؟"], ["طلال", "تقدر تستلم الطرد؟", "لا صعب"]]);
  const r = await h.say("سما", "جبت البطارية، وخلي الطرد عليا");
  assert(r);
  assertEquals(h.rows.length, 3);
  assertEquals([h.rows[0].status, h.rows[1].status, h.rows[2].to_user_id], ["done", "done", "سما"]);
  assertEquals(h.news.map((n) => n.to), ["منى", "وليد"]);
  assertStringIncludes(h.news[0].body, "جبت البطارية");
  assertStringIncludes(h.news[0].body, "بقت على سما");
});

Deno.test("a take-over that cannot be saved leaves the job where it was, and tells nobody", async () => {
  const h = home(["منى", "وليد", "سما"], "منى", [["وليد", "تقدر تجيب النظارة من المحل؟", "لا مش هقدر"]]);
  const port = h.port("سما");
  port.asks.insert = () => Promise.resolve("down");
  assertEquals(await familyReport("سما", "خلاص أنا هجيبه بدل وليد", port, NOW + 60_000), null);
  assertEquals([h.rows.length, h.rows[0].payload.notes?.length ?? 0, h.news.length], [1, 0, 0]);
});

Deno.test("two halves taken by two members: each ends with its taker, medicine keeps its rule, nothing lost or asked twice", async () => {
  const people = ["منى", "وليد", "سما", "طلال"];
  const h = home(people, "منى", [["وليد", "تقدر تجيب الدوا والعيش؟", "لا مش هقدر"]]);

  // First member takes bread using Gulf women's «إني».
  const r1 = await h.say("سما", "خلاص إني أجيب العيش عن وليد");
  assert(r1);
  assertEquals(h.rows.length, 2);
  assertEquals([h.rows[1].to_user_id, h.rows[1].payload.question], ["سما", "تجيب العيش"]);
  // Mid-state: bread names سما alone; asking about medicine does not re-ask bread.
  const midBread = await familyQuestionTurn("منى", { said: "مين هيجيب العيش؟", last: "", quoted: null, open: [] }, h.port("منى"), NOW + 120_000);
  assert(midBread && midBread.reply.includes("سما") && !midBread.reply.includes("وليد"), midBread?.reply);
  const midMed = await familyQuestionTurn("منى", { said: "مين هيجيب الدوا؟", last: "", quoted: null, open: [] }, h.port("منى"), NOW + 120_000);
  assert(midMed && midMed.reply.includes("تقدر تجيب الدوا؟") && !midMed.reply.includes("العيش"), midMed?.reply);

  // Medicine keeps its present rule: «خلاص أنا هاخد الدوا» never moves it.
  assertEquals(await h.say("طلال", "خلاص أنا هاخد الدوا"), null);
  assertEquals(h.rows.length, 2);

  // Failed save on second half leaves first half intact and second half untouched.
  const failPort = h.port("طلال");
  failPort.asks.insert = () => Promise.resolve("db down");
  const newsBefore = h.news.length;
  assertEquals(await familyReport("طلال", "خلاص أنا هجيب الدوا بدل وليد", failPort, NOW + 150_000), null);
  assertEquals([h.rows.length, h.rows[0].payload.notes?.length, h.news.length], [2, 1, newsBefore]);

  // Second member takes medicine properly.
  const r2 = await h.say("طلال", "خلاص أنا هجيب الدوا بدل وليد");
  assert(r2);
  assertEquals(h.rows.length, 3);
  assertEquals([h.rows[2].to_user_id, h.rows[2].payload.question], ["طلال", "تجيب الدوا"]);
  assertEquals(h.rows[0].payload.notes?.some((n) => n.handed?.all), true);

  // Plan and who-questions name each taker separately and never وليد; oneTrip offers nothing.
  const text = (await h.plan("منى", 0))!;
  assertStringIncludes(text, "سما");
  assertStringIncludes(text, "طلال");
  assert(!text.includes("وليد") && !text.includes("محتاج حد تاني"), text);
  const whoBread = await familyQuestionTurn("منى", { said: "مين هيجيب العيش؟", last: "", quoted: null, open: [] }, h.port("منى"), NOW + 240_000);
  assert(whoBread && whoBread.reply.includes("سما") && !whoBread.reply.includes("طلال") && !whoBread.reply.includes("وليد"), whoBread?.reply);
  const whoMed = await familyQuestionTurn("منى", { said: "مين هيجيب الدوا؟", last: "", quoted: null, open: [] }, h.port("منى"), NOW + 240_000);
  assert(whoMed && whoMed.reply.includes("طلال") && !whoMed.reply.includes("سما") && !whoMed.reply.includes("وليد"), whoMed?.reply);
  assertEquals(oneTrip(h.rows, people, () => false), null);

  // Closing each half closes only that half.
  assert(await h.say("سما", "جبت العيش"));
  assert(await h.say("طلال", "جبت الدوا"));
  assert(!(await h.plan("منى", 0))?.includes("لسه فاضل:"));
});

Deno.test("unanswered two-part row: first half named, second half taken with «خليها عليا», and a child cannot take over", async () => {
  const h = home(["منى", "وليد", "سما", "طلال", "يوسف"], "منى", [["وليد", "تقدر تجيب البطارية والعيش؟"]], ["يوسف"]);
  // A child can never take over a job.
  assertEquals(await h.say("يوسف", "خلاص إني أجيب العيش عن وليد"), null);
  assertEquals(await h.say("يوسف", "خلي البطارية عليا"), null);
  assertEquals([h.rows.length, h.news.length], [1, 0]);

  assert(await h.say("سما", "خلاص أنا هجيب البطارية بدل وليد"));
  assertEquals(h.rows[0].status, "delivered");
  assert(await h.say("طلال", "خليها عليا"));
  assertEquals([h.rows[0].status, h.rows.length, h.rows[2].to_user_id, h.rows[2].payload.question], ["done", 3, "طلال", "تجيب العيش"]);
  assertEquals(h.rows[0].payload.notes?.some((n) => n.handed?.all), true);
  // وليد was told once about البطارية and once about العيش, never asked twice.
  const toWalid = h.news.filter((n) => n.to === "وليد").map((n) => n.body);
  assertEquals(toWalid.length, 2);
  assert(toWalid[0].includes("البطارية") && !toWalid[0].includes("العيش"), toWalid[0]);
  assert(toWalid[1].includes("العيش") && !toWalid[1].includes("البطارية"), toWalid[1]);
});

Deno.test("B.3: planned-only row settles with answer=next, notification aggregates all hit rows, and standalone timed-next goes to set", async () => {
  const h = home(["أم فيصل", "فيصل", "سعد"], "أم فيصل", [
    ["فيصل", "تقدر ترتب العزبة وتعبي دبة الغاز؟"],
    ["فيصل", "تقدر تجيب شاي وقهوة معك؟"],
  ]);
  const r = await h.say(
    "فيصل",
    "ابشري يا يمة توي رتبت العزبة وعبيت دبة الغاز ودفعت ٩٠ ريال بس الشاي والقهوة باخذها بكرة الصبح قبل الطلعة",
  );
  assertEquals(r?.spent?.amount, 90);
  assertEquals(h.rows[1].status, "done");
  assertStringIncludes(h.rows[1].payload.answer ?? "", "الشاي والقهوة");
  const body = h.news[0].body;
  assertStringIncludes(body, "90 ريال");
  assertStringIncludes(body, "الشاي والقهوة");
  assert(!body.includes("مستنيين رد فيصل"), body);
  // Summary puts it under مترتب, not لسه فاضل and not مفيش حاجة فاضلة.
  const plan = (await h.plan("أم فيصل", 1000))!;
  assertStringIncludes(plan, "مترتب:");
  assertStringIncludes(plan, "الشاي والقهوة");
  assert(!plan.includes("مستنيين رد فيصل"), plan);
  assert(!plan.includes("مفيش حاجة فاضلة"), plan);

  // Standalone answer (no notes) with timed next also goes to set without «ولسه محدش أكّد».
  const h2 = home(["أم فيصل", "فيصل"], "أم فيصل", [
    ["فيصل", "تقدر تجيب شاي وقهوة معك؟", "الشاي والقهوة باخذها بكرة الصبح قبل الطلعة"],
  ]);
  const p2 = (await h2.plan("أم فيصل", 1000))!;
  assertStringIncludes(p2, "مترتب:");
  assert(!p2.includes("ولسه محدش أكّد"), p2);

  // Negative: vague non-timed answer stays in لسه فاضل with «ولسه محدش أكّد».
  const h3 = home(["هالة", "كريم"], "هالة", [
    ["كريم", "تقدر تجيب العيش؟", "بشوف بعدين"],
  ]);
  const p3 = (await h3.plan("هالة", 500))!;
  assertStringIncludes(p3, "لسه فاضل:");
});

Deno.test("B.4: single remaining part covered by next hides duplicate generic line; unmentioned second part stays", async () => {
  const h = home(["أم فيصل", "سعد"], "أم فيصل", [
    ["سعد", "عليك التموين"],
  ]);
  h.rows[0].payload.notes = [{
    by: "سعد",
    name: "سعد",
    at: new Date(NOW).toISOString(),
    next: "اللحم والخضار لسا باخذها بكرة الصبح قبل لا نمشي",
  }];
  const plan = (await h.plan("أم فيصل", 1000))!;
  assertStringIncludes(plan, "اللحم والخضار");
  assert(!plan.includes("«التموين»: لسه على سعد"), plan);
  assert(!plan.includes("خلص:\n- سعد: «التموين»"), plan);
  assert(!plan.includes("مفيش حاجة فاضلة"), plan);

  // Two remaining open parts where next only mentions neither: both stay in لسه فاضل.
  const h2 = home(["أم فيصل", "سعد"], "أم فيصل", [
    ["سعد", "عليك التموين ودبة الغاز"],
  ]);
  h2.rows[0].payload.notes = [{
    by: "سعد",
    name: "سعد",
    at: new Date(NOW).toISOString(),
    next: "اللحم والخضار لسا باخذها بكرة الصبح",
  }];
  const plan2 = (await h2.plan("أم فيصل", 1000))!;
  assertStringIncludes(plan2, "لسه فاضل:");
  assertStringIncludes(plan2, "التموين");
  assertStringIncludes(plan2, "دبة الغاز");
});

Deno.test("B.5: reminder skipped when already covered by open next/answer; sent when not covered", async () => {
  const sent: Array<{ to: string; text: string }> = [];
  const h = home(["أم فيصل", "سعد", "فيصل"], "أم فيصل", [
    ["سعد", "عليك التموين"],
  ]);
  h.rows[0].payload.notes = [{
    by: "سعد",
    name: "سعد",
    at: new Date(NOW).toISOString(),
    next: "اللحم والخضار لسا باخذها بكرة الصبح قبل لا نمشي",
  }];
  const portWithRelay = {
    ...h.port("أم فيصل"),
    relay: (to: string, text: string) => {
      sent.push({ to, text });
      return Promise.resolve("sent:open");
    },
  };
  const r1 = await familyQuestionTurn("أم فيصل", {
    said: "فيصل تكفى جب شاي وقهوة، وسعد لا تنسى اللحم والخضار",
    last: "",
    quoted: null,
    open: [],
  }, portWithRelay, NOW);
  assertEquals(sent.length, 1);
  assertEquals(sent[0].to, "فيصل");
  assertStringIncludes(r1!.reply, "«اللحم والخضار»: لسه على سعد.");

  // Egyptian reminder NOT covered sends normally.
  const sent2: Array<{ to: string; text: string }> = [];
  const h2 = home(["هالة", "كريم"], "هالة", [["كريم", "تقدر تجيب اللبن؟", "مش هقدر"]]);
  const r2 = await familyQuestionTurn("هالة", {
    said: "كريم ماتنساش العيش والجبنة",
    last: "",
    quoted: null,
    open: [],
  }, {
    ...h2.port("هالة"),
    relay: (to: string, text: string) => {
      sent2.push({ to, text });
      return Promise.resolve("sent:open");
    },
  }, NOW);
  assertEquals(sent2, [{ to: "كريم", text: "تقدر تجيب العيش والجبنة؟" }]);
  assert(r2 && !r2.reply.includes("لسه على"), r2?.reply);
});

Deno.test("whole-row takeover preserves linked appointment day and tasks", async () => {
  const h = home(["منى", "وليد", "سما"], "منى", [["وليد", "تقدر تودي ماما للدكتور؟", "أيوه"]]);
  const tasks = [{ id: "a1", title: "دكتور ماما", start: "2026-12-27T13:00:00.000Z", end: "2026-12-27T14:00:00.000Z" }];
  h.rows[0].payload = { ...h.rows[0].payload, day: "2026-12-27", tasks };
  assert(await h.say("سما", "خلاص أنا هودي ماما للدكتور بدل وليد"));
  assertEquals(h.rows.length, 2);
  assertEquals(h.rows[1].payload.day, "2026-12-27");
  assertEquals(h.rows[1].payload.tasks, tasks);
});
