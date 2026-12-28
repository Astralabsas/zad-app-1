// Who did what, joined: somebody at home says it, the rows and the notices change, and «وش صار» reads them. Made-up families, tables in memory.
import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import type { AskRow } from "./execAgentAsk.ts";
import { familyReport } from "./familyReport.ts";
import { type FamilyTurnPort, familyQuestionTurn } from "./familyQuestionTurn.ts";
import { buySteps, loadPlan, planQuestion, planQuestionAbout, planText } from "./openPlan.ts";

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
