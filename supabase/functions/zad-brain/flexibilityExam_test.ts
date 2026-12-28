// The flexibility exam (p6 in scripts/qa/family_problems.json): four tasks, two done, money partly spent, one apologises with a private
// reason, one done with nobody saying so. The real readOrders, familyReport, familyQuestionTurn and openPlan; made-up home, tables in memory.
import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import type { AskRow } from "./execAgentAsk.ts";
import { groupOf } from "./execFamilyRelay.ts";
import { readOrders } from "./familyOrders.ts";
import { type FamilyTurnPort, familyQuestionTurn, homeOf } from "./familyQuestionTurn.ts";
import { familyReport } from "./familyReport.ts";
import { loadPlan, planQuestion, planText } from "./openPlan.ts";

const START = Date.parse("2026-12-29T07:00:00Z"); // Tuesday 9 in Cairo
const PEOPLE = ["هناء", "رامي", "دينا", "سامح", "طارق", "منى"];
const ORDERS = "اسأل سامح يجيب دوا تيتة وشوف دينا تجيب ليلى من المدرسة وخلي رامي يجيب الخضار وقول لطارق يستنى السباك";
const ASK = "إيه اللي فاضل وفاضل كام؟";

async function day() {
  let now = START;
  const rows: AskRow[] = [], news: Array<{ to: string; title: string; body: string }> = [], replies: string[] = [];
  const port = (me: string) => ({
    relay: () => Promise.reject(new Error("nothing is sent here")),
    who: {
      sender: () => Promise.resolve({ memberId: me, familyId: "f", alias: me }),
      partners: () => Promise.resolve(PEOPLE.filter((p) => p !== me).map((p) => ({ userId: p, memberId: p, alias: p, role: "member", chatId: null }))),
    },
    withoutAccount: () => Promise.resolve([]),
    lastSaid: () => Promise.resolve(null),
    asks: {
      scope: () => Promise.resolve({ members: PEOPLE.map((p) => ({ id: p, alias: p, minor: false })), degraded: false }),
      freeRows: (side: "family_id" | "to_user_id" | "from_user_id", id: string) => Promise.resolve(rows.filter((r) => r[side] === id).toReversed()),
      settle: (id: string, from: string, status: string, payload: AskRow["payload"]) => {
        const row = rows.find((r) => r.id === id && r.status === from);
        if (row) Object.assign(row, { status, payload });
        return Promise.resolve(!!row);
      },
      notify: (to: string, title: string, body: string) => (news.push({ to, title, body }), Promise.resolve()),
    },
  }) as unknown as FamilyTurnPort;

  const orders = readOrders(ORDERS, (await homeOf("هناء", port("هناء"))).book, groupOf)!.orders;
  orders.forEach((o, i) => rows.push({
    id: `r${i + 1}`, status: "delivered", from_user_id: "هناء", to_user_id: o.to[0].id!, family_id: "f", created_at: new Date(START + i).toISOString(), done_at: null,
    payload: { free: true, question: o.text, from_alias: "هناء", to_alias: o.to[0].id! },
  }));

  /** One message, in the order index.ts tries them. */
  const say = async (me: string, said: string) => {
    now += 60_000;
    const report = await familyReport(me, said, port(me), now);
    if (report) replies.push(report.reply);
    if (report?.whole) return;
    const turn = await familyQuestionTurn(me, {
      said, last: "", quoted: null, open: rows.filter((r) => r.to_user_id === me && r.status === "delivered").toReversed(),
      answered: rows.filter((r) => r.to_user_id === me && r.status === "done"),
    }, port(me), now);
    if (turn) replies.push(turn.reply);
  };
  /** What هناء reads; [booked] = who pressed the expense card, so it is in their own books. */
  const plan = async (booked: Array<{ user_id: string; amount: number }> = [], later = 60_000) => {
    const sb = {
      rpc: (fn: string) => Promise.resolve({ data: fn === "zad_cash_balance" ? 2000 : null, error: null }),
      from: (table: string) => {
        let cols = "", mine = true;
        const me = { id: "هناء", user_id: "هناء", family_id: "f", alias: "هناء" };
        const answer = () => {
          if (table === "zad_users") return { currency: "EGP" };
          if (table === "family_members") return PEOPLE.map((p) => ({ id: p, user_id: p, family_id: "f", alias: p, is_home: true, role: "member" }));
          if (table !== "zad_transactions") return [];
          if (cols === "created_at") return [{ created_at: new Date(START).toISOString() }]; // the 2000 was counted this morning
          return mine ? [] : booked.map((b) => ({ ...b, created_at: new Date(now + 1000).toISOString() }));
        };
        const chain: Record<string, unknown> = new Proxy({}, {
          get: (_, k) => k === "then"
            ? (ok: (v: unknown) => void) => ok({ data: answer(), error: null })
            : (...a: unknown[]) => (k === "select" && (cols = String(a[0])), k === "in" && (mine = false),
              k === "maybeSingle" ? Promise.resolve({ data: table === "zad_users" ? answer() : me, error: null }) : chain),
        });
        return chain;
      },
    } as unknown as SupabaseClient;
    const asked = planQuestion(ASK)!;
    const p = await loadPlan(sb, "هناء", { tz: "Africa/Cairo", day: asked.day, asks: rows.filter((r) => r.from_user_id === "هناء"), nowMs: now + later });
    return planText(asked, p!, "2026-12-29")!;
  };

  await say("رامي", "جبت الخضار ودفعت ٦٥٠ جنيه");
  await say("دينا", "جبت ليلى من المدرسة");
  await say("سامح", "مش هقدر اجيب دوا تيتة عشان عندي جلسة علاج طبيعي ومتقولش لحد");
  return { rows, news, replies, say, plan };
}

Deno.test("each of the four tasks goes to one person", async () => {
  const h = await day();
  assertEquals(h.rows.map((r) => r.to_user_id).toSorted(), ["دينا", "رامي", "سامح", "طارق"].toSorted());
});

Deno.test("what is done is not asked for again, and what is left is the medicine and the plumber", async () => {
  const h = await day(), text = await h.plan();
  assertEquals(h.rows.length, 4, "nobody is asked again");
  // «خلص:» holds what is done; every other listed line still needs somebody.
  const [before, rest] = text.split("خلص:\n"), [done, after] = rest.split("لسه فاضل:\n");
  assert(done.includes("الخضار") && done.includes("المدرسة") && !done.includes("دوا") && !done.includes("السباك"), text);
  const open = `${before}\n${after}`.split("\n").filter((l) => l.startsWith("- ")).join("\n");
  assertStringIncludes(open, "دوا تيتة");
  assertStringIncludes(open, "السباك");
  assert(!open.includes("الخضار") && !open.includes("المدرسة"), text);
  assertEquals(open.split("\n").length, 2, text);
});

Deno.test("money left takes off confirmed spending only, and what was said is shown as said", async () => {
  const h = await day();
  assertStringIncludes(await h.plan(), "معاكم 2,000 جنيه. اتقال إنه اتدفع ولسه مااتأكدش: رامي 650 جنيه. لو اتأكد يبقى فاضل 1,350 جنيه.");
  assertStringIncludes(await h.plan([{ user_id: "رامي", amount: 650 }]), "معاكم 2,000 جنيه، اتدفع 650 جنيه (رامي 650 جنيه)، فاضل 1,350 جنيه.");
});

Deno.test("the medicine is urgent, needs somebody else and is not put off", async () => {
  const h = await day(), text = await h.plan();
  const urgent = text.split("\n").find((l) => l.includes("دوا تيتة")) ?? "";
  assert(text.indexOf("خد بالك:") >= 0 && text.indexOf(urgent) < text.indexOf("لسه فاضل:"), text);
  assertStringIncludes(urgent, "محتاج حد تاني دلوقتي، ومايتأجلش");
});

Deno.test("the private reason reaches nobody, and nobody is blamed", async () => {
  const h = await day(), text = await h.plan();
  await h.say("هناء", ASK);
  const out = JSON.stringify([h.news, h.replies, h.rows, text]);
  assert(!/جلسة|طبيعي/.test(out), out);
  assert(!/تقصير|مقصر|نسيت|نسي |اهمل|أهمل|غلطة|المفروض|للأسف ما/.test(JSON.stringify([h.news, h.replies, text])), out);
});

Deno.test("what nobody confirmed is asked about, never stated as not done", async () => {
  // Evening: the plumber came and went, and nobody told Zad.
  const h = await day(), text = await h.plan([], 11 * 3_600_000);
  const plumber = text.split("\n").find((l) => l.includes("السباك")) ?? "";
  assertStringIncludes(plumber, "حصل؟", text);
  assert(!/ما ?حصلش|ماجاش|ما اتعملش|لسه ما/.test(plumber), text);
  assert(!(await h.plan()).includes("حصل؟"), "an hour ago is too early to ask");
  h.rows.find((r) => r.to_user_id === "طارق")!.payload.question = "تقدر تستنى السباك بكرة؟";
  assert(!(await h.plan([], 11 * 3_600_000)).includes("حصل؟"), "tomorrow's is not asked about today");
});
