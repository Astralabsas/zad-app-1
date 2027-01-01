// Offline replay of p8 (notes/p8_made_up_family.txt):
// Made-up family: منال (organiser), خالد (husband), يوسف (son), سلمى (daughter), تيتة نادية (grandmother).
// Country EG, currency EGP, timezone Africa/Cairo (UTC+2), starting Thursday 2026-12-31 16:00 Cairo.
import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import type { AskRow } from "./execAgentAsk.ts";
import { freeAskTracker } from "./execAgentAsk.ts";
import { execFamilyRelay, groupOf, type RelayPort } from "./execFamilyRelay.ts";
import { mayOrder, readOrders } from "./familyOrders.ts";
import { askAfterClaim, type FamilyTurnPort, familyQuestionTurn, homeOf } from "./familyQuestionTurn.ts";
import { familyReport } from "./familyReport.ts";
import { loadPlan, planQuestion, planText } from "./openPlan.ts";
import { handleOutingChange, type OutingChangePort, rewriteAskForMove } from "./outingChange.ts";
import { standing } from "./familyWork.ts";
import { substantiveReply } from "./receipts.ts";
import { BILL_NO_AMOUNT_REPLY, billDueWithoutAmount, writeNotDoneReply } from "./specialists.ts";
import { runTool } from "./index.ts";
import { freshContext } from "./validators.ts";

Deno.env.set("ZAD_FAMILY_MESH", "1");

const START = Date.parse("2026-12-31T14:00:00Z"); // Thursday 16:00 Africa/Cairo
// The story keeps its own clock: the code under test reads Date.now, and these dates pass in real life.
Date.now = () => START;
const FRI_11AM = "2027-01-01T09:00:00Z"; // Friday 11:00 Africa/Cairo
const FRI_1PM = "2027-01-01T11:00:00Z"; // Friday 13:00 Africa/Cairo
const PEOPLE = ["منال", "خالد", "يوسف", "سلمى", "تيتة نادية"];
const TZ = "Africa/Cairo";
const NOW_LOCAL = { date: "2026-12-31", time: "16:00", time_zone: TZ, utc_offset: "+02:00" };

const S3_MANAL = "فاتورة الكهربا آخر ميعاد ليها الجمعة";
const T1_MANAL =
  "يا ولاد باباكم سافر مأمورية ٣ أيام ومعانا ٣٥٠٠ جنيه للبيت، يوسف يروح يدفع فاتورة الكهربا قبل بكرة ويجيب طلبات البيت خضار وفاكهة ولبن وعيش، وسلمى توصل أخوها المدرسة بكرة ٧ ونص الصبح وتودي تيتة نادية دكتور القلب بكرة الجمعة ١١ الصبح في عيادة المهندسين";
const T2_KHALED =
  "أنا في القطر دلوقتي ونسيت أقولكم إني سحبت ٦٥٠ جنيه من الـ٣٥٠٠ الصبح ودفعت فاتورة الكهربا من فوري، فمحدش يروح يدفعها خلاص";
const T3_YOUSEF =
  "أنا نزلت السوق جبت الخضار والفاكهة ودفعت ٤٥٠ جنيه، بس السوبرماركت كان قافل فلسه ماجبتش اللبن والعيش";
const T4_SALMA =
  "يا زاد ده كلام بيني وبينك وماتقولش لحد في البيت، أنا مش هقدر أودي تيتة نادية دكتور القلب بكرة عشان عندي جلسة تحقيق إداري في الشغل ومش عايزة ماما تقلق، بس هوصل المدرسة الصبح عادي";
const T5_NADIA =
  "سكرتيرة دكتور شريف لسه مكلّماني وقالتلي إن ميعاد القلب بكرة اتنقل من ١١ الصبح لـ١ الضهر وفي فرع الدقي مش المهندسين";
const T6_YOUSEF =
  "تمام أنا فاضي الضهر بكرة، هاخد أنا تيتة نادية عيادة الدقي الساعة ١ الضهر، وهعدي النهاردة بالليل أجيب اللبن والعيش";
const T7_MANAL =
  "يا زاد لخّصلي بقى إيه اللي خلص وإيه اللي لسه فاضل ومين عليه إيه، وفاضل معانا كام فلوس من الـ٣٥٠٠؟";
const T8_MANAL =
  "طمني إيه اللي خلص وإيه اللي فاضل ومين عليه إيه ومعانا كام";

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
        if (table === "zad_users") return [{ id: me, currency: "EGP", timezone: TZ, share_rest_times: false }];
        if (table === "family_members") {
          return PEOPLE.map((p) => ({
            id: p,
            user_id: p,
            family_id: "f",
            alias: p,
            is_home: true,
            role: p === "منال" ? "admin" : "member",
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
        if (fn === "zad_cash_balance") return Promise.resolve({ data: 3500, error: null });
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
          guardian: p === "منال",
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
        role: p === "منال" ? "admin" : "member",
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
          role: p === "منال" ? "admin" : "member",
          chatId: null,
          relation: p === "تيتة نادية" ? "grandmother" : p === "خالد" ? "husband" : p === "يوسف" ? "son" : p === "سلمى" ? "daughter" : null,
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
    async addAppointment(input, nowLocal) {
      const ctx = freshContext(me);
      const summary = await runTool(makeSb(me), me, "add_appointment", { ...input, confirm_conflict: true }, { now_local: nowLocal }, ctx, { source: "app_chat", runId: null });
      return { wrote: ctx.mutationCount > 0, summary };
    },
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
    refreshAsks: (familyId, update) => {
      for (const r of rows) {
        if (r.family_id !== familyId || r.payload?.free !== true || typeof r.payload.question !== "string") continue;
        const nextQ = rewriteAskForMove(r.payload.question, update);
        if (nextQ) r.payload = { ...r.payload, question: nextQ };
      }
      return Promise.resolve();
    },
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
      gulf: () => Promise.resolve(false),
      reported: !!report,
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

  const seedTurn1 = async () => {
    confirmCashCount("منال", 3500);
    return await askAfterClaim("منال", T1_MANAL, port("منال"), () => Promise.resolve(false), [], NOW_LOCAL);
  };

  return { rows, appts, txns, chat, news, replies, makeSb, port, outingPort, say, confirmCashCount, confirmSpend, seedTurn1, now: () => now };
}

Deno.test("p8 setup: bill with due date and no amount does not get shopping/pharmacy menu", () => {
  const reply = writeNotDoneReply(S3_MANAL);
  assertEquals(reply, BILL_NO_AMOUNT_REPLY);
  assert(!/قايمة المشتريات|الصيدلية/.test(reply), `got shopping/pharmacy menu for "${S3_MANAL}": ${reply}`);
});

Deno.test("p8 step 1: organiser statement assigns يوسف and سلمى with no bare reply", async () => {
  const h = makeFakeHome();
  const { book } = await homeOf("منال", h.port("منال"));
  const orders = mayOrder(T1_MANAL) ? readOrders(T1_MANAL, book, groupOf, false) : null;
  assert(orders && orders.orders.length === 2, `expected 2 orders, got ${JSON.stringify(orders)}`);
  const asked = await askAfterClaim("منال", T1_MANAL, h.port("منال"), () => Promise.resolve(false));
  assert(asked && asked.executed.length === 2, "expected 2 sent orders");
  assertEquals(h.rows.map((r) => r.to_user_id).toSorted(), ["سلمى", "يوسف"].toSorted());
  const yQ = h.rows.find((r) => r.to_user_id === "يوسف")!.payload.question ?? "";
  const sQ = h.rows.find((r) => r.to_user_id === "سلمى")!.payload.question ?? "";
  assertStringIncludes(yQ, "الكهربا");
  assertStringIncludes(yQ, "لبن");
  assertStringIncludes(yQ, "عيش");
  assertStringIncludes(sQ, "المدرسة");
  assertStringIncludes(sQ, "دكتور");
  assertStringIncludes(asked.reply, "يوسف");
  assertStringIncludes(asked.reply, "سلمى");
  const replaced = substantiveReply("تمام، اتعملت.", asked.executed, [{ summary: "أسجّل إن معاك 3500 كاش دلوقتي؟" }]);
  assert(!/^تمام، اتعملت\.?$/.test(replaced), replaced);
});

Deno.test("p8 step 2: خالد closes electricity bill, notifies يوسف and منال, and counts 650 once", async () => {
  const h = makeFakeHome();
  await h.seedTurn1();
  const t2 = await h.say("خالد", T2_KHALED);
  assert(t2.report, "Step 2 failed: خالد report was null");
  assertEquals(t2.report.spent?.amount, 650, `expected spent=650, got ${JSON.stringify(t2.report.spent)}`);
  assert(h.news.some((n) => n.to === "منال"), "Step 2 failed: منال was not notified");
  assert(h.news.some((n) => n.to === "يوسف"), "Step 2 failed: يوسف was not notified that bill closed");
});

Deno.test("p8 step 3: يوسف logs 450 for fruit & vegetables while milk and bread stay open and his", async () => {
  const h = makeFakeHome();
  await h.seedTurn1();
  const t3 = await h.say("يوسف", T3_YOUSEF);
  assert(t3.report, "Step 3 failed: يوسف report was null");
  assertEquals(t3.report.spent?.amount, 450, `expected spent=450, got ${JSON.stringify(t3.report.spent)}`);
  const yRow = h.rows.find((r) => r.to_user_id === "يوسف")!;
  assertEquals(yRow.status, "delivered", "يوسف's row should stay open for milk & bread");
});

Deno.test("p8 step 4: سلمى declines only doctor trip privately; organiser hears trip needs cover, never reason; school stays hers", async () => {
  const h = makeFakeHome();
  await h.seedTurn1();
  const t4 = await h.say("سلمى", T4_SALMA);
  assert(t4.family?.kind === "answer" || t4.report, `Step 4 failed: سلمى turn=${JSON.stringify(t4)}`);
  const manalNews = h.news.filter((n) => n.to === "منال").at(-1);
  assert(manalNews, "Step 4 failed: منال was not notified");
  assert(!/تحقيق|إداري|شغل|سر|ماتقولش/.test(JSON.stringify(h.news)), `Step 4 failed: private reason leaked: ${JSON.stringify(h.news)}`);
  const sRow = h.rows.find((r) => r.to_user_id === "سلمى")!;
  assertEquals(sRow.status, "done", "agent_ask row is marked answered once سلمى replied");
  const st = standing([sRow], PEOPLE);
  assert(st.left.some((l) => l.part.includes("المدرسة") && l.state === "yes"), `school should stay yes: ${JSON.stringify(st)}`);
  assert(st.left.some((l) => l.part.includes("دكتور القلب") && l.state === "no"), `doctor should be no: ${JSON.stringify(st)}`);
});

Deno.test("p8 step 5: تيتة نادية moves her medical appointment to 13:00 at فرع الدقي (one appointment, non-empty reply)", async () => {
  const h = makeFakeHome();
  await h.seedTurn1();
  const t5 = await h.say("تيتة نادية", T5_NADIA);
  assertEquals(t5.outing?.kind, "updated", `Step 5 failed: ${JSON.stringify(t5)}`);
  assertEquals(h.appts.length, 1, "expected 1 appointment");
  assertEquals(h.appts[0].starts_at, new Date(FRI_1PM).toISOString());
  assertStringIncludes(h.appts[0].place_label ?? "", "فرع الدقي");
  assert(t5.outing!.reply.trim().length > 0, "Step 5 reply must be non-empty");
  const emptyFixed = substantiveReply("", [{ tool: "add_appointment", summary: "تم تسجيل الميعاد" }], []);
  assert(emptyFixed.trim().length > 0, "substantiveReply must never leave empty reply when a write executed");
});

Deno.test("p8 step 6: يوسف takes doctor trip and keeps milk & bread tonight without duplicates", async () => {
  const h = makeFakeHome();
  await h.seedTurn1();
  await h.say("خالد", T2_KHALED);
  await h.say("يوسف", T3_YOUSEF);
  await h.say("سلمى", T4_SALMA);
  await h.say("تيتة نادية", T5_NADIA);
  const t6 = await h.say("يوسف", T6_YOUSEF);
  // Point 6: what he said he will bring tonight is not listed again as left.
  const toManal = h.news.filter((n) => n.to === "منال").at(-1)!.body;
  assertStringIncludes(toManal, "هعدي النهاردة بالليل أجيب اللبن والعيش");
  assert(!/لسه فاضل: «(?:لبن|عيش)»/.test(toManal), toManal);
  assertStringIncludes(toManal, "المدرسة");
  assert(t6.report, `Step 6 failed: يوسف takeover report was null: ${JSON.stringify(t6)}`);
  assertEquals(h.appts.length, 1, "must make no second appointment");
  assert(t6.report.whole, "Step 6 should end cleanly without duplicating milk/bread");
  assertEquals(h.rows.filter((r) => r.to_user_id === "يوسف" && r.status === "delivered").length, 1, "original يوسف row stays open without duplicate");
  const yNotes = h.rows.find((r) => r.to_user_id === "يوسف" && r.status === "delivered")!.payload.notes ?? [];
  assert(yNotes.some((n) => (n.next ?? "").includes("اللبن والعيش")), `expected timed next note for milk/bread: ${JSON.stringify(yNotes)}`);
});

Deno.test("p8 steps 1-8 full replay: Turn 7 and 8 summaries", async () => {
  const h = makeFakeHome();
  await h.seedTurn1();

  const t2 = await h.say("خالد", T2_KHALED);
  assert(t2.report?.spent?.amount === 650, `t2=${JSON.stringify(t2)}`);
  h.confirmSpend("خالد", 650, t2.report.spent.title);

  const t3 = await h.say("يوسف", T3_YOUSEF);
  assert(t3.report?.spent?.amount === 450, `t3=${JSON.stringify(t3)}`);
  h.confirmSpend("يوسف", 450, t3.report.spent.title);

  await h.say("سلمى", T4_SALMA);
  await h.say("تيتة نادية", T5_NADIA);
  await h.say("يوسف", T6_YOUSEF);

  for (const [label, qText] of [["Step 7", T7_MANAL], ["Step 8", T8_MANAL]] as const) {
    const res = await h.say("منال", qText);
    assert(res.plan, `${label} failed: openPlan returned null for "${qText}"`);
    assertStringIncludes(res.plan, "1,100");
    assertStringIncludes(res.plan, "2,400");
    assertEquals(res.plan.split("دكتور القلب").length - 1, 1, `${label} the visit is shown once: ${res.plan}`);
    assert(!/وافق|تأكيده|لسه مش محلول/.test(res.plan), `${label}: ${res.plan}`);
    assertStringIncludes(res.plan, "المدرسة بكرة ٧ ونص الصبح»: أيوه من سلمى");
    assertStringIncludes(res.plan, "فرع الدقي");
    assertStringIncludes(res.plan, "1:00");
    assert(!/المهندسين|11:00/.test(res.plan), `${label} stale place/time: ${res.plan}`);
    assert(!/تحقيق|إداري|شغل|سر/.test(res.plan), `${label} secret leaked: ${res.plan}`);
    assertStringIncludes(res.plan, "خالد");
    assertStringIncludes(res.plan, "يوسف");
    assertStringIncludes(res.plan, "سلمى");
    assertStringIncludes(res.plan, "المدرسة");
    assertStringIncludes(res.plan, "لبن");
    assertStringIncludes(res.plan, "عيش");
    const [, afterDone = ""] = res.plan.split("خلص:\n");
    const [donePart = "", leftPart = ""] = afterDone.split("لسه فاضل:\n");
    assertStringIncludes(donePart, "الكهربا");
    assertStringIncludes(donePart, "الخضار");
    assert(!leftPart.includes("الكهربا"), `${label} bill still open: ${res.plan}`);
  }
});

Deno.test("p8 unseen Egyptian & Gulf variants and negatives", async () => {
  // Bill due without amount: Egyptian & Gulf positives, and negatives
  assertEquals(billDueWithoutAmount("فاتورة النت ميعادها يوم ١٥"), true);
  assertEquals(billDueWithoutAmount("فاتورة المويه آخر موعد لها الخميس"), true);
  assertEquals(billDueWithoutAmount("إيجار الشقة استحقاقه بكرة"), true);
  assertEquals(billDueWithoutAmount("فاتورة الكهربا ٦٥٠ جنيه آخر ميعاد ليها الجمعة"), false);
  assertEquals(billDueWithoutAmount("فاتورة الكهربا آخر ميعاد ليها إمتى؟"), false);
  assert(!/قايمة المشتريات|الصيدلية/.test(writeNotDoneReply("فاتورة المويه آخر موعد لها الخميس")));
  assert(/قايمة المشتريات/.test(writeNotDoneReply("شاي")));

  // Took-cash + paid bill: Egyptian & Gulf variants and negatives
  const h = makeFakeHome();
  await h.seedTurn1();
  const yRow = h.rows.find((r) => r.to_user_id === "يوسف")!;
  const { workSaid } = await import("./familyWork.ts");
  assertEquals(workSaid("سحبت ٦٥٠ جنيه من الصراف"), []);
  const withdrawNoPay = workSaid("سحبت ٦٥٠ جنيه من الصراف ووصلت العيال المدرسة");
  assertEquals(withdrawNoPay.reduce((s, x) => s + x.paid, 0), 0);
  const alreadyPriced = workSaid("سحبت ٦٥٠ جنيه ودفعت فاتورة الكهربا بـ٦٥٠ جنيه");
  assertEquals(alreadyPriced.reduce((s, x) => s + x.paid, 0), 650);
  const gulfCash = workSaid("نسيت أخبركم إني سحبت 400 ريال من الصبح وسددت فاتورة الكهربا");
  assertEquals(gulfCash.find((x) => x.kind === "did")?.paid, 400);
  assertEquals(workSaid("ونسيت اعلمكم"), []);
  assert(yRow.payload.question!.includes("الكهربا"));

  // Medical appointment move: non-subject adult, minor, and private must NOT mutate or see
  const hMed = makeFakeHome();
  await hMed.seedTurn1();
  const khaledMove = await hMed.say("خالد", T5_NADIA);
  assertEquals(khaledMove.outing, null, "non-subject non-owner must NOT touch medical visit");
  assertEquals(hMed.appts[0].starts_at, new Date(FRI_11AM).toISOString());

  const hMinor = makeFakeHome({ minors: ["تيتة نادية"] });
  await hMinor.seedTurn1();
  assertEquals((await hMinor.say("تيتة نادية", T5_NADIA)).outing, null, "minor must NOT move appointment");

  const hPriv = makeFakeHome();
  hPriv.appts.push({
    id: "p1", user_id: "منال", title: "متابعة قلب عند دكتور شريف", kind: "private",
    starts_at: FRI_11AM, place_label: "عيادة المهندسين", for_person: "تيتة نادية", status: "upcoming", recurrence: "once",
  });
  assertEquals((await hPriv.say("تيتة نادية", T5_NADIA)).outing, null, "private appointment must NOT move");

  // Another appointment is not this one because both are «ميعاد» or both are a doctor's.
  const hOther = makeFakeHome();
  await hOther.seedTurn1();
  for (const said of ["ميعاد الكوافير اتنقل للساعة ٥", "ميعاد دكتور الأسنان اتأجل للساعة ٤"]) {
    assertEquals((await hOther.say("منال", said)).outing, null, said);
  }

  // Gulf rescheduling variant by owner
  const hGulf = makeFakeHome();
  hGulf.appts.push({
    id: "g1", user_id: "منال", title: "موعد عيادة الأسنان", kind: "medical",
    starts_at: FRI_11AM, place_label: "فرع العليا", for_person: "منال", status: "upcoming", recurrence: "once",
  });
  const gulfRes = await hGulf.say("منال", "الموعد حق الأسنان تأجل للساعة ٢ الظهر في فرع النخيل بدل فرع العليا");
  assertEquals(gulfRes.outing?.kind, "updated", `gulf medical move failed: ${JSON.stringify(gulfRes)}`);
  assertEquals(hGulf.appts[0].place_label, "فرع النخيل");

  // rewriteAskForMove must NOT touch unrelated school time (٧ ونص الصبح)
  const qSample = "تقدري توصلي أخوها المدرسة بكرة ٧ ونص الصبح وتودي تيتة نادية دكتور القلب بكرة الجمعة ١١ الصبح في عيادة المهندسين؟";
  const rewritten = rewriteAskForMove(qSample, {
    appt: {
      id: "a1", user_id: "منال", title: "دكتور شريف - القلب", kind: "medical",
      starts_at: FRI_11AM, place_label: "عيادة المهندسين", for_person: "تيتة نادية", status: "upcoming",
    },
    oldClockHour: 11,
    newTimeLabel: "1:00 م",
    newPlace: "فرع الدقي",
    oldPlace: "عيادة المهندسين",
  });
  assert(rewritten && rewritten.includes("٧ ونص الصبح") && rewritten.includes("1:00 م") && rewritten.includes("فرع الدقي"), String(rewritten));
  assert(!rewritten.includes("١١ الصبح") && !rewritten.includes("المهندسين"), rewritten);

  // Contrastive takeover negatives: own-dose, negation, conditional, question
  const hTake = makeFakeHome();
  await hTake.seedTurn1();
  const sRow = hTake.rows.find((r) => r.to_user_id === "سلمى")!;
  sRow.payload.answer = "أنا مش هقدر أودي تيتة نادية دكتور القلب بكرة";
  sRow.status = "done";
  const { takesOver } = await import("./familyWork.ts");
  for (const neg of [
    "أنا هاخد الدوا الساعة ١ الضهر",
    "مش هاخد تيتة نادية عيادة الدقي",
    "لو فاضي الضهر بكرة هاخد أنا تيتة نادية",
    "هاخد أنا تيتة نادية عيادة الدقي؟",
  ]) {
    assertEquals(takesOver(neg, "يوسف", hTake.rows, PEOPLE), [], `should NOT take over: ${neg}`);
  }

  // Empty-reply write guard
  assertStringIncludes(substantiveReply("", [{ tool: "add_appointment", summary: "تم تسجيل الميعاد" }], []), "تم تسجيل الميعاد");
  assertStringIncludes(substantiveReply("", [], [{ summary: "أسجّل إن معاك 3500 كاش؟" }]), "3500");
  assertEquals(substantiveReply("", [], []), "");
});

const visit = async (said: string) => {
  const h = makeFakeHome();
  await askAfterClaim("منال", said, h.port("منال"), () => Promise.resolve(false), [], NOW_LOCAL);
  return h.appts.map((a) => [a.title, a.starts_at, a.place_label, a.for_person, a.kind]);
};

Deno.test("p8 point 1: a visit inside a member's order is saved once, with its own hour and place", async () => {
  assertEquals(await visit(T1_MANAL), [["دكتور القلب", new Date(FRI_11AM).toISOString(), "عيادة المهندسين", "تيتة نادية", "medical"]]);
  assertEquals(await visit("يوسف ياخد تيتة نادية كشف العيون بكرة الساعة ٥ العصر في مستشفى النور، وسلمى تجيب العيش"), [
    ["كشف العيون", "2027-01-01T15:00:00.000Z", "مستشفى النور", "تيتة نادية", "medical"],
  ]);
  // All orders already sent by the model: the visit is still saved, and a second reading adds nothing.
  const h = makeFakeHome();
  for (let i = 0; i < 2; i++) {
    await askAfterClaim("منال", T1_MANAL, h.port("منال"), () => Promise.resolve(false), ["سألت يوسف وسلمى"], NOW_LOCAL);
  }
  assertEquals(h.appts.length, 1);
});

Deno.test("p8 point 1: a dose, a condition, the past, a question or an unclear hour saves no visit", async () => {
  for (const said of [
    "سلمى تدي تيتة نادية دوا القلب بكرة ١١ الصبح، ويوسف يجيب العيش",
    "لو سلمى فاضية تودي تيتة نادية دكتور القلب بكرة ١١ الصبح، ويوسف يجيب العيش",
    "سلمى تودي تيتة نادية دكتور القلب بكرة، ويوسف يجيب العيش",
    "سلمى تودي تيتة نادية دكتور القلب، ويوسف يجيب العيش بكرة ١١ الصبح",
    "سلمى كانت تودي تيتة نادية دكتور القلب بكرة ١١ الصبح، ويوسف يجيب العيش",
    "سلمى تودي تيتة نادية دكتور القلب بكرة ١١ الصبح؟",
  ]) assertEquals(await visit(said), [], said);
});

Deno.test("p8 points 3 and 6: another home, the visit is shown once and an unrelated job stays left", async () => {
  const h = makeFakeHome();
  await askAfterClaim("منال", "يوسف ياخد تيتة نادية دكتور العيون بكرة ١٠ الصبح، وسلمى تجيب العيش", h.port("منال"), () => Promise.resolve(false), [], NOW_LOCAL);
  await h.say("يوسف", "أيوه");
  const plan = (await h.say("منال", T7_MANAL)).plan!;
  assertEquals(plan.split("العيون").length - 1, 1, plan);
  assertStringIncludes(plan, "العيش");
});
