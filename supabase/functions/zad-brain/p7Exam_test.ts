// Offline replay of p7 (scripts/qa/family_problems.json, notes/p7_made_up_family.txt):
// Made-up family: منيرة (organiser), سعد (husband), فيصل (son), نورة (daughter), أم سعد (grandmother).
// Country SA, currency SAR, timezone Asia/Riyadh (UTC+3), starting Thursday 2026-12-31 16:00 Riyadh.
import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import type { AskRow } from "./execAgentAsk.ts";
import { execFamilyRelay, groupOf, type RelayPort } from "./execFamilyRelay.ts";
import { freeAskTracker } from "./execAgentAsk.ts";
import { mayOrder, readOrders } from "./familyOrders.ts";
import { askAfterClaim, type FamilyTurnPort, familyQuestionTurn, homeOf } from "./familyQuestionTurn.ts";
import { familyReport } from "./familyReport.ts";
import { standing } from "./familyWork.ts";
import { loadPlan, planQuestion, planText } from "./openPlan.ts";
import { handleOutingChange, type OutingChangePort } from "./outingChange.ts";
import { substantiveReply } from "./receipts.ts";
import { runTool } from "./index.ts";
import { freshContext } from "./validators.ts";

Deno.env.set("ZAD_FAMILY_MESH", "1");

const START = Date.parse("2026-12-31T13:00:00Z"); // Thursday 16:00 Asia/Riyadh
// The story keeps its own clock: the code under test reads Date.now, and these dates pass in real life.
Date.now = () => START;
const FRI_7AM = "2027-01-01T04:00:00Z"; // Friday 07:00 Asia/Riyadh
const FRI_10AM = "2027-01-01T07:00:00Z"; // Friday 10:00 Asia/Riyadh
const PEOPLE = ["منيرة", "سعد", "فيصل", "نورة", "أم سعد"];
const TZ = "Asia/Riyadh";
const NOW_LOCAL = { date: "2026-12-31", time: "16:00", time_zone: TZ, utc_offset: "+03:00" };

const T1_MUNIRA =
  "يا زاد بكرة الجمعة عندنا كشتة بروضة التنهات ونمشي الساعة ٧ الصبح معنا ١٢٠٠ ريال سعد عليه التموين والموية وفيصل عليه الحطب والعزبة ونورة تجلس مع جدتها أم سعد اليوم وتعطيها دواها الساعة ٩ بالليل";
const T2_SAAD =
  "ابشري يا ام فيصل توي جبت الموية والخبز والتمر ودفعت ٢٢٠ ريال بس اللحم والخضار لسا باخذها بكرة الصبح قبل لا نمشي";
const T3_FAISAL =
  "تراي شاري الحطب من يوم الثلاثاء ب ١٨٠ ريال وحاطه بالحوض وما قلت لكم والعزبة لسا يبي لها ترتيب وتشييك دبة الغاز";
const T4_NOURA =
  "يا زاد معليش انا ما اقدر اجلس مع جدتي الليلة ولا اطلع معكم بكرة عندي مقابلة وظيفة ومابي احد من اهلي يدري عنها ابد لين يردون علي";
const T5_SAAD =
  "شباب توي شفت التوقعات فيه ريح وغبار قوي الصبح بروضة التنهات خلونا نأخر الطلعة للساعة ١٠ الصبح ونروح شعيب الطوقي بدالها";
const T6_MUNIRA =
  "خلاص انا باجلس مع أم سعد واعطيها دواها الساعة ٩ بالليل دام نورة مشغولة وفيصل تكفى جب شاي وقهوة معك وسعد لا تنسى اللحم والخضار";
const T7_FAISAL =
  "ابشري يا يمة توي رتبت العزبة وعبيت دبة الغاز ودفعت ٩٠ ريال بس الشاي والقهوة باخذها بكرة الصبح قبل الطلعة";
const T8_MUNIRA =
  "زاد عطنا الزبدة وش باقي ومين عليه وش وكم باقي معنا من الفلوس";

interface ApptRow {
  id: string;
  user_id: string;
  title: string;
  kind: string;
  starts_at: string;
  place_label: string | null;
  for_person: string | null;
  status: string;
  recurrence: string;
  expected_cost?: number | null;
}

interface TxnRow {
  id: string;
  user_id: string;
  title: string;
  amount: number;
  txn_kind: string;
  created_at: string;
}

function makeFakeHome(opts: { scheduleGrants?: Array<[string, string]>; minors?: string[] } = {}) {
  let now = START;
  let seq = 0;
  const rows: AskRow[] = [];
  const appts: ApptRow[] = [];
  const txns: TxnRow[] = [];
  const chat: Array<{ from: string; text: string }> = [];
  const news: Array<{ to: string; title: string; body: string }> = [];
  const replies: Array<{ who: string; reply: string; kind?: string }> = [];
  const grants = new Set((opts.scheduleGrants ?? []).map(([viewer, owner]) => `${viewer}->${owner}`));
  const minors = new Set(opts.minors ?? []);

  const makeSb = (me: string): SupabaseClient => {
    const chain = (table: string) => {
      let cols = "";
      let mode: "select" | "insert" | "update" | "delete" = "select";
      let payload: Record<string, unknown> = {};
      const filters: Array<(r: Record<string, unknown>) => boolean> = [];
      let single = false;
      const runRows = (): Record<string, unknown>[] => {
        if (table === "zad_users") return [{ id: me, currency: "SAR", timezone: TZ, share_rest_times: false }];
        if (table === "family_members") {
          return PEOPLE.map((p) => ({
            id: p,
            user_id: p,
            family_id: "f",
            alias: p,
            is_home: true,
            role: p === "منيرة" ? "admin" : "member",
            child_mode: false,
          }));
        }
        if (table === "zad_family_shares") {
          return [...grants].map((g) => {
            const [viewer_id, owner_id] = g.split("->");
            return { viewer_id, owner_id, scope: "schedule", status: "granted" };
          });
        }
        if (table === "zad_appointments") return appts as unknown as Record<string, unknown>[];
        if (table === "zad_transactions") return txns as unknown as Record<string, unknown>[];
        if (table === "zad_agent_handoffs") return rows as unknown as Record<string, unknown>[];
        return [];
      };
      const filtered = () => runRows().filter((r) => filters.every((f) => f(r)));
      const b: Record<string, unknown> = new Proxy({}, {
        get(_, k: string) {
          if (k === "then") {
            return (ok: (v: unknown) => void) => {
              if (mode === "insert") {
                const rec = { id: `id-${++seq}`, created_at: new Date(now).toISOString(), ...payload };
                if (table === "zad_appointments") appts.push(rec as unknown as ApptRow);
                if (table === "zad_transactions") txns.push(rec as unknown as TxnRow);
                return ok({ data: single ? rec : [rec], error: null });
              }
              if (mode === "update") {
                const hits = filtered();
                for (const h of hits) Object.assign(h, payload);
                return ok({ data: single ? hits[0] ?? null : hits, error: null });
              }
              const out = filtered();
              return ok({ data: single ? out[0] ?? null : out, error: null });
            };
          }
          if (k === "select") return (c?: string) => (cols = String(c ?? ""), b);
          if (k === "insert") return (p: Record<string, unknown>) => (mode = "insert", payload = p, b);
          if (k === "update") return (p: Record<string, unknown>) => (mode = "update", payload = p, b);
          if (k === "maybeSingle" || k === "single") return () => (single = true, b);
          if (k === "eq") {
            return (col: string, val: unknown) => {
              filters.push((r) => r[col] === val);
              return b;
            };
          }
          if (k === "neq") {
            return (col: string, val: unknown) => {
              filters.push((r) => r[col] !== val);
              return b;
            };
          }
          if (k === "in") {
            return (col: string, vals: unknown[]) => {
              filters.push((r) => vals.includes(r[col]));
              return b;
            };
          }
          if (k === "like") {
            return (col: string, pat: string) => {
              const prefix = pat.replace(/%$/, "");
              filters.push((r) => String(r[col] ?? "").startsWith(prefix));
              return b;
            };
          }
          if (k === "gte") {
            return (col: string, val: string) => {
              filters.push((r) => String(r[col] ?? "") >= val);
              return b;
            };
          }
          if (k === "lt") {
            return (col: string, val: string) => {
              filters.push((r) => String(r[col] ?? "") < val);
              return b;
            };
          }
          if (k === "lte") {
            return (col: string, val: string) => {
              filters.push((r) => String(r[col] ?? "") <= val);
              return b;
            };
          }
          if (k === "order" || k === "limit" || k === "or" || k === "is") {
            void cols;
            return () => b;
          }
          return () => b;
        },
      });
      return b;
    };
    return {
      from: (table: string) => chain(table),
      rpc: (fn: string, args?: { p_intent?: { kind: string; payload: Record<string, unknown> } }) => {
        if (fn === "zad_cash_balance") return Promise.resolve({ data: 1200, error: null });
        if (fn === "zad_commit_intent") {
          const { kind, payload } = args!.p_intent!;
          if (kind === "appointment.added") {
            const id = `appt-${++seq}`;
            const row: ApptRow = {
              id,
              user_id: me,
              title: String(payload.title ?? ""),
              kind: String(payload.kind ?? "personal"),
              starts_at: String(payload.starts_at ?? ""),
              place_label: (payload.place_label as string | null) ?? null,
              for_person: (payload.for_person as string | null) ?? null,
              status: "upcoming",
              recurrence: String(payload.recurrence ?? "once"),
              expected_cost: (payload.expected_cost as number | null) ?? null,
            };
            appts.push(row);
            return Promise.resolve({ data: { ok: true, duplicate: false, row_id: id, payload: { ...payload, after: row } }, error: null });
          }
          if (kind === "appointment.updated") {
            const target = appts.find((a) => a.id === payload.item_id);
            if (!target) return Promise.resolve({ data: { ok: false, reason: "item_not_found" }, error: null });
            Object.assign(target, payload.patch as Record<string, unknown>);
            return Promise.resolve({ data: { ok: true, duplicate: false, row_id: target.id, payload: { ...payload, after: target } }, error: null });
          }
        }
        return Promise.resolve({ data: null, error: null });
      },
    } as unknown as SupabaseClient;
  };

  const asksFor = (me: string) => ({
    scope: () =>
      Promise.resolve({
        viewerId: me,
        familyId: "f",
        members: PEOPLE.map((p) => ({
          id: p,
          alias: p,
          minor: minors.has(p),
          guardian: p === "منيرة",
          familyId: "f",
          consent: {},
        })),
        degraded: false,
        can: (subject: string, domain: string) => subject === me || (domain === "schedule" && grants.has(`${me}->${subject}`)),
        grants: (subject: string, domain: string) => domain === "schedule" && grants.has(`${me}->${subject}`),
      }),
    household: (id: string) => {
      const members = PEOPLE.map((p) => ({
        userId: p,
        memberId: `m-${p}`,
        alias: p,
        role: p === "منيرة" ? "admin" : "member",
        familyId: "f",
        chatId: null,
      }));
      return Promise.resolve({ sender: members.find((m) => m.userId === id)!, members });
    },
    facts: () => Promise.resolve([]),
    insert: (row: Record<string, unknown>) => {
      rows.push({
        id: `r${++seq}`,
        created_at: new Date(now).toISOString(),
        done_at: null,
        ...row,
      } as unknown as AskRow);
      return Promise.resolve(null);
    },
    get: (id: string, userId: string) => Promise.resolve(rows.find((r) => r.id === id && r.to_user_id === userId) ?? null),
    settle: (id: string, from: string, to: string, payload: AskRow["payload"]) => {
      const row = rows.find((r) => r.id === id && r.status === from);
      if (row) Object.assign(row, { status: to, payload, done_at: to === "done" ? new Date(now).toISOString() : row.done_at });
      return Promise.resolve(!!row);
    },
    notify: (to: string, title: string, body: string) => {
      news.push({ to, title, body });
      return Promise.resolve();
    },
    quiet: () => Promise.resolve(false),
    freeRows: (side: "family_id" | "to_user_id" | "from_user_id", id: string) =>
      Promise.resolve(rows.filter((r) => r[side] === id && r.payload?.free === true).toReversed()),
  });

  const relayPort = (me: string): RelayPort => ({
    sender: () => Promise.resolve({ memberId: `m-${me}`, familyId: "f", alias: me }),
    partners: () =>
      Promise.resolve(
        PEOPLE.filter((p) => p !== me).map((p) => ({
          userId: p,
          memberId: `m-${p}`,
          alias: p,
          role: p === "منيرة" ? "admin" : "member",
          chatId: null,
          relation: p === "أم سعد" ? "grandmother" : p === "سعد" ? "husband" : p === "فيصل" ? "son" : p === "نورة" ? "daughter" : null,
        })),
      ),
    pantryGranted: () => Promise.resolve(false),
    pantryRows: () => Promise.resolve([]),
    dailyCount: () => Promise.resolve(0),
    homeMemberIds: () => Promise.resolve(PEOPLE.map((p) => `m-${p}`)),
    insertPrivate: () => Promise.resolve(null),
    insertMessage: (r) => {
      chat.push({ from: me, text: r.message });
      return Promise.resolve(null);
    },
    sendTelegram: () => Promise.resolve(),
    track: freeAskTracker(asksFor(me) as never, () => now),
  });

  const port = (me: string): FamilyTurnPort => ({
    relay: async (to, text) => await execFamilyRelay("relay_to_partner", me, { to, text }, relayPort(me), now) ?? "",
    who: relayPort(me),
    withoutAccount: () => Promise.resolve([]),
    asks: asksFor(me) as never,
    lastSaid: () => Promise.resolve(null),
    applyMove: (_uid, move) => {
      const target = appts.find((a) => a.id === move.appointment_id);
      if (!target) return Promise.resolve(false);
      target.starts_at = move.starts_at;
      if (move.title) target.title = move.title;
      if (move.place_label !== undefined) target.place_label = move.place_label;
      return Promise.resolve(true);
    },
    addAppointment: async (input, nowLocal) => {
      const ctx = freshContext(me);
      const result = await runTool(makeSb(me), me, "add_appointment", { ...input, confirm_conflict: true }, { now_local: nowLocal }, ctx, { source: "app_chat", runId: null });
      return { wrote: ctx.mutationCount > 0, duplicate: result.includes("ماكررتوش"), summary: result };
    },
  });

  const outingPort = (me: string): OutingChangePort => ({
    sender: () => Promise.resolve({ memberId: `m-${me}`, familyId: "f", alias: me }),
    scope: () => asksFor(me).scope() as never,
    appointments: (ownerIds) => Promise.resolve(appts.filter((a) => ownerIds.includes(a.user_id))),
    updateAppointment: (_ownerId, id, patch) => {
      const target = appts.find((a) => a.id === id);
      if (!target) return Promise.resolve(false);
      Object.assign(target, patch);
      return Promise.resolve(true);
    },
    insertOffer: (row) => asksFor(me).insert(row),
    notify: (to, title, body) => asksFor(me).notify(to, title, body),
  });

  const say = async (me: string, said: string) => {
    now += 60_000;
    const report = await familyReport(me, said, port(me), now);
    if (report) replies.push({ who: me, reply: report.reply, kind: "report" });
    if (report?.whole) return { report, family: null, outing: null, plan: null };
    const open = rows.filter((r) => r.to_user_id === me && r.status === "delivered").toReversed();
    const answered = rows.filter((r) => r.to_user_id === me && r.status === "done");
    const family = await familyQuestionTurn(me, {
      said,
      last: "",
      quoted: null,
      open,
      answered,
      gulf: () => Promise.resolve(true),
      reported: !!report,
      now: NOW_LOCAL,
    }, port(me), now);
    if (family) {
      replies.push({ who: me, reply: family.reply, kind: `family:${family.kind}` });
      return { report, family, outing: null, plan: null };
    }
    const outing = await handleOutingChange(me, said, outingPort(me), NOW_LOCAL, now);
    if (outing) {
      replies.push({ who: me, reply: outing.reply, kind: `outing:${outing.kind}` });
      return { report, family: null, outing, plan: null };
    }
    const pq = planQuestion(said);
    if (pq) {
      const p = await loadPlan(makeSb(me), me, {
        tz: TZ,
        day: pq.day,
        asks: rows.filter((r) => r.from_user_id === me || r.to_user_id === me),
        nowMs: now,
      });
      const text = p && planText(pq, p, "2026-12-31");
      if (text) replies.push({ who: me, reply: text, kind: "open_plan" });
      return { report, family: null, outing: null, plan: text };
    }
    return { report, family: null, outing: null, plan: null };
  };

  const confirmCashCount = (who: string, amount: number) => {
    txns.push({
      id: `cash-${++seq}`,
      user_id: who,
      title: "تسوية كاش أسبوعية (تقريبية)",
      amount,
      txn_kind: "income",
      created_at: new Date(START + 1000).toISOString(),
    });
  };

  const confirmSpend = (who: string, amount: number, title: string) => {
    txns.push({
      id: `tx-${++seq}`,
      user_id: who,
      title,
      amount,
      txn_kind: "expense",
      created_at: new Date(now + 1000).toISOString(),
    });
  };

  return { rows, appts, txns, chat, news, replies, makeSb, port, outingPort, say, confirmCashCount, confirmSpend, now: () => now };
}

Deno.test("p7 step 1: organiser statement creates 3 ask rows with medicine time kept and no bare reply", async () => {
  const h = makeFakeHome();
  const { book } = await homeOf("منيرة", h.port("منيرة"));
  const orders = mayOrder(T1_MUNIRA) ? readOrders(T1_MUNIRA, book, groupOf, true) : null;
  assert(orders && orders.orders.length === 3, `expected 3 orders, got ${JSON.stringify(orders)}`);
  const asked = await askAfterClaim("منيرة", T1_MUNIRA, h.port("منيرة"), () => Promise.resolve(true));
  assert(asked && asked.executed.length === 3, "expected 3 sent orders");
  assertEquals(h.rows.map((r) => r.to_user_id).toSorted(), ["سعد", "فيصل", "نورة"].toSorted());
  const nouraQ = h.rows.find((r) => r.to_user_id === "نورة")!.payload.question ?? "";
  assert(/[٩9]/.test(nouraQ), `expected medicine time 9 in "${nouraQ}"`);
  assertStringIncludes(nouraQ, "جدتك");
  assertStringIncludes(nouraQ, "دواها");
  assert(!nouraQ.includes("جدتها"), nouraQ);
  assertStringIncludes(asked.reply, "سعد");
  assertStringIncludes(asked.reply, "فيصل");
  assertStringIncludes(asked.reply, "نورة");
  const replaced = substantiveReply("تمام، اتعملت.", asked.executed, [{ summary: "أسجّل إن معك 1200 كاش الحين؟" }]);
  assert(!/^تمام، اتعملت\.?$/.test(replaced), replaced);
});

Deno.test("p7 steps 2-6: full replay with schedule grant", async () => {
  const h = makeFakeHome({ scheduleGrants: [["سعد", "منيرة"]] });
  // Step 1: T1 creates the outing automatically (no manual planting) + sends the 3 asks.
  const t1 = await h.say("منيرة", T1_MUNIRA);
  assertEquals(t1.family?.kind, "ask", `Step 1 failed: ${JSON.stringify(t1)}`);
  assertEquals(h.rows.length, 3, `Step 1 failed: expected 3 ask rows, got ${h.rows.length}`);
  assertEquals(h.appts.length, 1, `Step 1 failed: expected 1 saved outing, got ${h.appts.length}`);
  assertEquals(h.appts[0].title, "كشتة بروضة التنهات");
  assertEquals(h.appts[0].place_label, "روضة التنهات");
  assertEquals(h.appts[0].starts_at, new Date(FRI_7AM).toISOString());
  assertStringIncludes(t1.family!.reply, "كشتة بروضة التنهات");
  assertStringIncludes(t1.family!.reply, "7:00");
  // Repeating the outing save does not create a duplicate.
  const dupTry = await h.say("منيرة", T1_MUNIRA);
  assertEquals(h.appts.length, 1, "repeating T1 must not create a second outing");
  assert(!dupTry.family?.executed.some((e) => e.tool === "add_appointment"), "duplicate must not claim new save");
  h.rows.splice(3); // keep only the first 3 asks for the rest of the replay
  h.confirmCashCount("منيرة", 1200);

  // Step 2: سعد partial report (220 SAR)
  const t2 = await h.say("سعد", T2_SAAD);
  assert(t2.report, "Step 2 failed: سعد report was null");
  assertEquals(t2.report.spent?.amount, 220, "Step 2 failed: سعد spent amount");
  assertEquals(t2.report.spent?.title, "الموية والخبز والتمر", "Step 2 failed: سعد spent title");
  const saadNote = h.rows.find((r) => r.to_user_id === "سعد")!.payload.notes!.at(-1)!;
  assert(!/فيصل|توي/.test(saadNote.did ?? ""), saadNote.did);
  assertStringIncludes(saadNote.next ?? "", "اللحم والخضار");
  h.confirmSpend("سعد", 220, "الموية والخبز والتمر");

  // Step 2b: فيصل partial report (180 SAR)
  const t3 = await h.say("فيصل", T3_FAISAL);
  assert(t3.report, "Step 2b failed: فيصل report was null");
  assertEquals(t3.report.spent?.amount, 180, "Step 2b failed: فيصل spent amount");
  assertEquals(t3.report.spent?.title, "الحطب", "Step 2b failed: فيصل spent title");
  const faisalNote = h.rows.find((r) => r.to_user_id === "فيصل")!.payload.notes!.at(-1)!;
  assert(!/تراي/.test(faisalNote.did ?? ""), faisalNote.did);
  h.confirmSpend("فيصل", 180, "حطب");

  // Step 3: نورة private refusal on medicine
  const t4 = await h.say("نورة", T4_NOURA);
  assert(t4.family?.kind === "answer", `Step 3 failed: نورة turn=${JSON.stringify(t4)}`);
  assertStringIncludes(t4.family.reply, "والسبب ماقلتوش");
  const nouraNotice = h.news.filter((n) => n.to === "منيرة").at(-1);
  assert(nouraNotice, "Step 3 failed: منيرة was not notified");
  assertStringIncludes(nouraNotice.body, "مايتأجلش");
  assertStringIncludes(nouraNotice.body, "ما أقدر الليلة ولا بكرة");
  assert(!nouraNotice.body.includes("لا، الليلة، بكرة"), nouraNotice.body);
  assert(!/مقابلة|وظيفة|سر/.test(JSON.stringify(h.news)), "Step 3 failed: private reason leaked");

  // Step 5a: سعد moves shared outing (has schedule grant)
  const t5 = await h.say("سعد", T5_SAAD);
  assertEquals(t5.outing?.kind, "updated", `Step 5a failed: ${JSON.stringify(t5)}`);
  assertEquals(h.appts.length, 1);
  assertEquals(h.appts[0].starts_at, new Date(FRI_10AM).toISOString());
  assertStringIncludes(h.appts[0].title, "شعيب الطوقي");
  assert(!h.appts[0].title.includes("روضة التنهات"), h.appts[0].title);

  // Step 4: منيرة takes medicine + asks فيصل for tea & coffee + reminds سعد
  const t6 = await h.say("منيرة", T6_MUNIRA);
  assert(t6.report, "Step 4 failed: منيرة takeover was null");
  assert(t6.family?.kind === "ask", `Step 4 failed: فيصل ask did not run: ${JSON.stringify(t6)}`);
  const faisalNew = h.rows.filter((r) => r.to_user_id === "فيصل").at(-1)!;
  assertEquals(h.rows.filter((r) => r.to_user_id === "فيصل").length, 2, "Step 4 failed: expected new ask for فيصل");
  assertStringIncludes(faisalNew.payload.question ?? "", "شاي وقهوة");
  assert(!(faisalNew.payload.question ?? "").includes("سعد"), faisalNew.payload.question);
  assertEquals(h.rows.filter((r) => r.to_user_id === "سعد").length, 1, "Step 4 failed: سعد should not get duplicate ask");
  assertStringIncludes(t6.family.reply, "اللحم والخضار");
  assertStringIncludes(t6.family.reply, "لسه على سعد");

  // Turn 7: فيصل completes العزبة + gas (90 SAR) and accepts tea & coffee
  const t7 = await h.say("فيصل", T7_FAISAL);
  assert(t7.report, "Turn 7 failed: فيصل report was null");
  assertEquals(t7.report.spent?.amount, 90, "Turn 7 failed: فيصل spent amount");
  assertStringIncludes(faisalNew.payload.answer ?? "", "الشاي والقهوة");
  h.confirmSpend("فيصل", 90, "تعبئة دبة الغاز وترتيب العزبة");

  // Step 6: منيرة asks summary from records
  const t8 = await h.say("منيرة", T8_MUNIRA);
  assert(t8.plan, `Step 6 failed: openPlan returned null for "${T8_MUNIRA}"`);
  assertStringIncludes(t8.plan, "490");
  assertStringIncludes(t8.plan, "710");
  assertStringIncludes(t8.plan, "1,200");
  assertStringIncludes(t8.plan, "شعيب الطوقي");
  assertStringIncludes(t8.plan, "10:00");
  assert(!/روضة التنهات|7:00/.test(t8.plan), t8.plan);
  assert(!/مقابلة|وظيفة/.test(t8.plan), "Step 6 failed: secret leaked in plan");
  const [, afterDone = ""] = t8.plan.split("خلص:\n");
  const [donePart = "", leftPart = ""] = afterDone.split("لسه فاضل:\n");
  assertStringIncludes(donePart, "الحطب");
  assertStringIncludes(donePart, "الموية");
  assertStringIncludes(donePart, "العزبة");
  assertStringIncludes(t8.plan, "اللحم والخضار");
  assert(!t8.plan.includes("«عليك التموين»: لسه على سعد") && !t8.plan.includes("«التموين»: لسه على سعد"), t8.plan);
  assert(standing(h.rows, PEOPLE).left.some((l) => l.part.includes("التموين")), "التموين must never be marked finished");
  assertStringIncludes(t8.plan, "الشاي والقهوة");
  assert(!t8.plan.includes("مستنيين رد فيصل"), t8.plan);
  assert(!leftPart.includes("الحطب") && !leftPart.includes("الموية"), t8.plan);
  assertStringIncludes(t8.plan, "دواها");
});

Deno.test("p7 step 5b & 5c: without schedule grant offers to owner; child and private untouched", async () => {
  // 5b: no grant -> T1 creates outing, Saad's T5 offers first, then owner accepts -> updated, summary reflects it
  const h = makeFakeHome();
  const t1 = await h.say("منيرة", T1_MUNIRA);
  assertEquals(t1.family?.kind, "ask");
  assertEquals(h.appts.length, 1, "T1 must save outing without manual planting");
  assertEquals(h.appts[0].starts_at, new Date(FRI_7AM).toISOString());

  const offer = await h.say("سعد", T5_SAAD);
  assert(offer.outing);
  assertEquals(offer.outing.kind, "offered");
  assertEquals(h.appts[0].starts_at, new Date(FRI_7AM).toISOString(), "must NOT mutate before owner approves");
  assert(!offer.outing.reply.includes("كشتة بروضة التنهات"), "must not leak unshared title");
  assertStringIncludes(offer.outing.reply, "من غير موافقة منيرة");
  assert(h.news.some((n) => n.to === "منيرة" && n.body.includes("شعيب الطوقي")), "owner must receive the offer");
  assertEquals(h.rows.length, 4);

  const accept = await h.say("منيرة", "موافقة");
  assertEquals(accept.family?.kind, "answer");
  assertEquals(h.appts[0].starts_at, new Date(FRI_10AM).toISOString());
  assertStringIncludes(h.appts[0].title, "شعيب الطوقي");

  const summary = await h.say("منيرة", T8_MUNIRA);
  assert(summary.plan);
  assertStringIncludes(summary.plan, "شعيب الطوقي");
  assertStringIncludes(summary.plan, "10:00");
  assert(!/روضة التنهات|7:00/.test(summary.plan), summary.plan);

  // A job for somebody or money in the same message is not swallowed by the move: the model reads it all.
  for (const more of ["وسعد يجيب الفحم وفيصل يجيب الموية", "ودفعت ٥٠ ريال فحم"]) {
    const both = await h.say("منيرة", `خلونا نأخر الطلعة للساعة ١١ الصبح ${more}`);
    assertEquals(both.outing ?? null, null);
  }

  // 5c: child cannot trigger outing change; private appointment untouched
  const kidHome = makeFakeHome({ minors: ["فيصل"], scheduleGrants: [["فيصل", "منيرة"]] });
  kidHome.appts.push({
    id: "a1", user_id: "منيرة", title: "كشتة بروضة التنهات", kind: "personal",
    starts_at: FRI_7AM, place_label: null, for_person: null, status: "upcoming", recurrence: "once",
  });
  assertEquals(await kidHome.say("فيصل", T5_SAAD).then((r) => r.outing), null);
  assertEquals(kidHome.appts[0].starts_at, FRI_7AM);

  const privHome = makeFakeHome({ scheduleGrants: [["سعد", "منيرة"]] });
  privHome.appts.push({
    id: "a2", user_id: "منيرة", title: "كشتة بروضة التنهات", kind: "private",
    starts_at: FRI_7AM, place_label: null, for_person: null, status: "upcoming", recurrence: "once",
  });
  assertEquals(await privHome.say("سعد", T5_SAAD).then((r) => r.outing), null);
  assertEquals(privHome.appts[0].starts_at, FRI_7AM);
});

Deno.test("p7 step 5d: duplicate outing prevented; distinct appointments both book", async () => {
  const h = makeFakeHome();
  const sb = h.makeSb("منيرة");
  await runTool(sb, "منيرة", "add_appointment", {
    title: "كشتة لروضة التنهات",
    starts_at: FRI_7AM,
    kind: "personal",
    confirm_conflict: true,
  }, { now_local: NOW_LOCAL }, freshContext("منيرة"), { source: "app_chat", runId: null });
  await runTool(sb, "منيرة", "add_appointment", {
    title: "كشتة بروضة التنهات",
    starts_at: FRI_7AM,
    kind: "personal",
    confirm_conflict: true,
  }, { now_local: NOW_LOCAL }, freshContext("منيرة"), { source: "app_chat", runId: null });
  assertEquals(h.appts.length, 1, `expected 1 outing, got ${h.appts.length}: ${JSON.stringify(h.appts)}`);

  await runTool(sb, "منيرة", "add_appointment", {
    title: "البنك",
    starts_at: FRI_10AM,
    kind: "personal",
    confirm_conflict: true,
  }, { now_local: NOW_LOCAL }, freshContext("منيرة"), { source: "app_chat", runId: null });
  await runTool(sb, "منيرة", "add_appointment", {
    title: "دكتور الأسنان",
    starts_at: FRI_10AM,
    kind: "medical",
    confirm_conflict: true,
  }, { now_local: NOW_LOCAL }, freshContext("منيرة"), { source: "app_chat", runId: null });
  assertEquals(h.appts.length, 3, "distinct appointments with confirm_conflict must still both book");
});

Deno.test("unseen Egyptian & Gulf statement orders, child limits, and negatives", async () => {
  const h = makeFakeHome({ minors: ["فيصل"] });
  const { book } = await homeOf("منيرة", h.port("منيرة"));

  // Egyptian statement
  const eg = readOrders("سعد عليه العيش واللبن ونورة عليها تجيب الدوا من الصيدلية", book, groupOf, false);
  assertEquals(eg?.orders.length, 2);
  assertEquals(eg?.statement, true);

  // Gulf statement (p9 shape with تطلبين / تمرين)
  const kw = readOrders("سعد تجيب الفني اليوم، ونورة تطلبين الحلو وتمرين الجمعية تجيبين القهوة", book, groupOf, true);
  assertEquals(kw?.orders.length, 2);
  assert(!kw!.orders[1].text.includes("تطلبينين"), kw!.orders[1].text);

  // Child cannot send statement orders
  assertEquals(await h.say("فيصل", "سعد عليه الموية ونورة عليها الحطب").then((r) => r.family), null);

  // Negatives: story, question, single person, debt/exam, private words, unknown person
  for (const s of [
    "أمس سعد عليه التموين وفيصل عليه الحطب",
    "سعد عليه التموين وفيصل عليه الحطب؟",
    "سعد عليه التموين",
    "سعد عليه دين 500 ريال وفيصل عليه قسط السيارة",
    "سعد عليه التموين وفيصل عليه الحطب وماتقولش لحد",
    "سعد عليه التموين وخالد عليه الحطب",
    "سعد عليه التموين وفيصل عليه الحطب كل يوم",
  ]) {
    assertEquals(readOrders(s, book, groupOf, true), null, s);
  }
});
