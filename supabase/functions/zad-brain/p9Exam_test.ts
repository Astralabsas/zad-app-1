// Offline replay of p9 (notes/p9_made_up_family.txt):
// Made-up Kuwaiti family: أم طلال (organiser), أبو طلال (husband), طلال (son), دلال (daughter), يدتي شيخة (grandmother).
// Country KW, currency KWD, timezone Asia/Kuwait (UTC+3), starting Thursday 2026-12-31 17:00 Kuwait.
import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { inDialect } from "../_shared/gulfWording.ts";
import type { AskRow } from "./execAgentAsk.ts";
import { freeAskTracker } from "./execAgentAsk.ts";
import { execFamilyRelay, groupOf, type RelayPort } from "./execFamilyRelay.ts";
import { mayOrder, readOrders } from "./familyOrders.ts";
import { askAfterClaim, type FamilyTurnPort, familyQuestionTurn, homeOf, sentTo } from "./familyQuestionTurn.ts";
import { familyReport } from "./familyReport.ts";
import { verdictOf } from "./familyQuestion.ts";
import { spentOn, standing, workSaid } from "./familyWork.ts";
import { matterAside, matterSaid, openNotes } from "./homeMatter.ts";
import { fixRelativeDay } from "./noGuess.ts";
import { loadPlan, planQuestion, planText } from "./openPlan.ts";
import { handleOutingChange, type OutingChangePort, readOutingChange, rewriteAskForMove } from "./outingChange.ts";
import { appendBeforeFeeAsk, substantiveReply } from "./receipts.ts";
import { statedCash } from "./statedCash.ts";
import { correctedStart } from "./saidTime.ts";
import { runTool } from "./index.ts";
import { freshContext } from "./validators.ts";

Deno.env.set("ZAD_FAMILY_MESH", "1");

const START = Date.parse("2026-12-31T14:00:00Z"); // Thursday 17:00 Asia/Kuwait
// The story keeps its own clock: the code under test reads Date.now, and these dates pass in real life.
Date.now = () => START;
const FRI_8AM = "2027-01-01T05:00:00Z"; // Friday 08:00 Asia/Kuwait
const FRI_9AM = "2027-01-01T06:00:00Z"; // Friday 09:00 Asia/Kuwait
const FRI_10AM = "2027-01-01T07:00:00Z"; // Friday 10:00 Asia/Kuwait
const FRI_6PM = "2027-01-01T15:00:00Z"; // Friday 18:00 Asia/Kuwait
const PEOPLE = ["أم طلال", "أبو طلال", "طلال", "دلال", "يدتي شيخة"];
const TZ = "Asia/Kuwait";
const NOW_LOCAL = { date: "2026-12-31", time: "17:00", time_zone: TZ, utc_offset: "+03:00" };

const S1_UM_TALAL = "عزومة أهل الخطيب في البيت يوم الجمعة المغرب";
const S2_UM_TALAL = "تكييف الصالة خربان ويبي له تصليح قبل العزومة";
const S3_UM_TALAL = "يدتي شيخة عندها مراجعة ضغط في المستوصف باچر الصبح";
const T1_UM_TALAL =
  "يا جماعة أهل الخطيب معزومين عندنا باچر الجمعة المغرب وتكييف الصالة خرب، ومعانا ميزانية ٢٥٠ دينار بس لكل شي، طلال تجيب فني التكييف اليوم وتاخذ يدتي شيخة مراجعة الضغط في مستوصف الروضة باچر ٩ الصبح، ودلال تطلبين الحلو والقهوة وتمرين الجمعية تجيبين أغراض العشا";
const T2_ABU_TALAL =
  "توني راد من بره، ترا أنا مريت المحمصة الصبح وخذيت القهوة والتمور ودفعت ٣٥ دينار من الـ٢٥٠، يعني لا تطلبين قهوة يا دلال";
const T3_DALAL =
  "خوش شي يبا، أنا الحين طلبت صواني الحلو ودفعت ٤٥ دينار، بس باقي لي أغراض العشا من الجمعية بروح لها الليلة";
const T4_TALAL =
  "زاد خل الكلام بيني وبينك ولا تقول لأحد في البيت، باچر الصبح ما أقدر أودي يدتي شيخة المستوصف لأن عندي موعد مع محامي عشان شيك مرتجع وما أبيهم يحاتون، بس فني التكييف بيي اليوم";
const T5_SHAIKHA =
  "توهم دقوا علي من المستوصف وقالوا دكتورتي باچر بتداوم في مستوصف الشامية مو الروضة، والموعد صار الساعة ١٠ الصبح بدل ٩";
const T6_TALAL =
  "فني التكييف خلص وبدل القطعة وأخذ ٦٠ دينار، الصالة صارت باردة";
const T7_ABU_TALAL =
  "خلاص أنا باچر الصبح فاضي، أنا اللي باخذ يدتي شيخة مستوصف الشامية الساعة ١٠ الصبح";
const T8_UM_TALAL =
  "زاد عطني الزبدة الحين، شنو اللي خلص وشنو اللي باقي ومنو عليه شنو، وكم باقي لنا من الـ٢٥٠ دينار؟";
const T9_UM_TALAL =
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

interface MemRow {
  id: string;
  user_id: string;
  family_id: string | null;
  scope: string;
  note: string;
  valid_from: string;
  valid_until: string;
  confidence?: number;
  frozen?: boolean;
  superseded_by?: string | null;
  last_seen?: string;
  embedding?: unknown;
}

interface DecisionRow {
  id: string;
  user_id: string;
  label: string;
  decided_at: string;
  one_time_cost: number;
  kind: string | null;
  reviews: number;
  result: string | null;
}

function makeFakeHome(opts: { scheduleGrants?: Array<[string, string]>; minors?: string[] } = {}) {
  let now = START;
  let seq = 0;
  const rows: AskRow[] = [];
  const appts: ApptRow[] = [];
  const txns: TxnRow[] = [];
  const memories: MemRow[] = [];
  const decisions: DecisionRow[] = [];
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
        if (table === "zad_users") return [{ id: me, currency: "KWD", timezone: TZ, share_rest_times: false }];
        if (table === "family_members") {
          return PEOPLE.map((p) => ({
            id: p,
            user_id: p,
            family_id: "f",
            alias: p,
            is_home: true,
            role: p === "أم طلال" ? "admin" : "member",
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
        if (table === "zad_memory") return memories as unknown as Record<string, unknown>[];
        if (table === "zad_decision_log") return decisions as unknown as Record<string, unknown>[];
        return [];
      };
      const filtered = () => runRows().filter((r) => filters.every((f) => f(r)));
      const b: Record<string, unknown> = new Proxy({}, {
        get(_, k: string) {
          if (k === "then") {
            return (ok: (v: unknown) => void) => {
              if (mode === "insert") {
                const rec = { id: `id-${++seq}`, created_at: new Date(now).toISOString(), superseded_by: null, ...payload };
                if (table === "zad_appointments") appts.push(rec as unknown as ApptRow);
                if (table === "zad_transactions") txns.push(rec as unknown as TxnRow);
                if (table === "zad_memory") memories.push(rec as unknown as MemRow);
                if (table === "zad_decision_log") decisions.push(rec as unknown as DecisionRow);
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
          if (k === "is") {
            return (col: string, val: unknown) => {
              filters.push((r) => (val === null ? r[col] == null : r[col] === val));
              return b;
            };
          }
          if (k === "gt") {
            return (col: string, val: string) => {
              filters.push((r) => String(r[col] ?? "") > val);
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
          if (k === "or") {
            return (expr: string) => {
              if (table === "zad_memory") {
                const parts = expr.split(",").map((s) => s.trim());
                filters.push((r) =>
                  parts.some((p) => {
                    const [col, op, val] = p.split(".");
                    return op === "eq" && String(r[col] ?? "") === val;
                  })
                );
              }
              return b;
            };
          }
          if (k === "order" || k === "limit" || k === "not") {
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
        if (fn === "zad_cash_balance") {
          const own = txns.filter((t) => t.user_id === me);
          return Promise.resolve({ data: own.reduce((n, t) => n + (t.txn_kind === "income" ? t.amount : -t.amount), 0), error: null });
        }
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
          guardian: p === "أم طلال",
          familyId: "f",
          consent: {},
        })),
        degraded: false,
        can: (subject: string, domain: string) =>
          subject === me || (domain === "schedule" && grants.has(`${me}->${subject}`)) || (domain === "memory" && !minors.has(me) && !minors.has(subject)),
        grants: (subject: string, domain: string) => domain === "schedule" && grants.has(`${me}->${subject}`),
      }),
    household: (id: string) => {
      const members = PEOPLE.map((p) => ({
        userId: p,
        memberId: `m-${p}`,
        alias: p,
        role: p === "أم طلال" ? "admin" : "member",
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
          role: p === "أم طلال" ? "admin" : "member",
          chatId: null,
          relation: p === "يدتي شيخة" ? "grandmother" : p === "أبو طلال" ? "husband" : p === "طلال" ? "son" : p === "دلال" ? "daughter" : null,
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
      const changed: AskRow[] = [];
      for (const r of rows) {
        if (r.family_id !== familyId || r.payload?.free !== true || typeof r.payload.question !== "string") continue;
        const nextQ = rewriteAskForMove(r.payload.question, update);
        if (!nextQ) continue;
        r.payload = { ...r.payload, question: nextQ };
        changed.push(r);
      }
      return Promise.resolve(changed);
    },
  });

  const say = async (me: string, said: string) => {
    now += 60_000;
    const report = await familyReport(me, said, port(me), now);
    const matterLine = report?.whole
      ? await matterAside(makeSb(me), me, said, [], () => Promise.resolve(TZ), now)
      : null;
    if (report) replies.push({ who: me, reply: [report.reply, matterLine].filter(Boolean).join("\n\n"), kind: "report" });
    if (report?.whole) return { report, matterLine, family: null, outing: null, plan: null };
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
    }, port(me), now);
    if (family) {
      const mLine = await matterAside(makeSb(me), me, said, family.kind === "answer" ? open.map((q) => q.payload.question ?? "") : [], () => Promise.resolve(TZ), now);
      replies.push({ who: me, reply: [family.reply, mLine].filter(Boolean).join("\n\n"), kind: `family:${family.kind}` });
      return { report, matterLine: mLine, family, outing: null, plan: null };
    }
    const outing = await handleOutingChange(me, said, outingPort(me), NOW_LOCAL, now);
    if (outing) {
      replies.push({ who: me, reply: outing.reply, kind: `outing:${outing.kind}` });
      return { report, matterLine: null, family: null, outing, plan: null };
    }
    const pq = planQuestion(said);
    if (pq) {
      const p = await loadPlan(makeSb(me), me, {
        tz: TZ,
        day: pq.day,
        of: pq.of,
        asks: rows.filter((r) => r.from_user_id === me || r.to_user_id === me),
        nowMs: now,
      });
      const text = p && planText(pq, p, "2026-12-31");
      if (text) replies.push({ who: me, reply: text, kind: "open_plan" });
      return { report, matterLine: null, family: null, outing: null, plan: text };
    }
    return { report, matterLine: null, family: null, outing: null, plan: null };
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

  const seedSetupAndTurn1 = async () => {
    const sb = makeSb("أم طلال");
    // Setup 1: dinner appointment
    await runTool(sb, "أم طلال", "add_appointment", {
      title: "عزومة أهل الخطيب",
      starts_at: FRI_6PM,
      kind: "family",
      confirm_conflict: true,
    }, { now_local: NOW_LOCAL }, freshContext("أم طلال"), { source: "app_chat", runId: null });
    // Setup 2: broken AC home matter
    await matterAside(sb, "أم طلال", S2_UM_TALAL, [], () => Promise.resolve(TZ), now);
    // Setup 3: clinic visit initially at 08:00 without place
    await runTool(sb, "أم طلال", "add_appointment", {
      title: "مراجعة ضغط يدتي شيخة في المستوصف",
      starts_at: FRI_8AM,
      kind: "medical",
      for_person: "يدتي شيخة",
      confirm_conflict: true,
    }, { now_local: NOW_LOCAL }, freshContext("أم طلال"), { source: "app_chat", runId: null });
    // Turn 1: model refines appointment to 09:00 at مستوصف الروضة
    await runTool(sb, "أم طلال", "add_appointment", {
      title: "مراجعة ضغط يدتي شيخة في مستوصف الروضة",
      starts_at: FRI_9AM,
      kind: "medical",
      for_person: "يدتي شيخة",
      place_label: "مستوصف الروضة",
      confirm_conflict: true,
    }, { now_local: NOW_LOCAL }, freshContext("أم طلال"), { source: "app_chat", runId: null });
    confirmCashCount("أم طلال", 250);
    return await askAfterClaim("أم طلال", T1_UM_TALAL, port("أم طلال"), () => Promise.resolve(true));
  };

  return { rows, appts, txns, memories, decisions, chat, news, replies, makeSb, port, outingPort, say, confirmCashCount, confirmSpend, seedSetupAndTurn1, now: () => now };
}

Deno.test("p9 step 1: 2nd-person orders reach طلال and دلال with right gender and one clinic appointment", async () => {
  const h = makeFakeHome();
  const { book } = await homeOf("أم طلال", h.port("أم طلال"));
  const orders = mayOrder(T1_UM_TALAL) ? readOrders(T1_UM_TALAL, book, groupOf, true) : null;
  assert(orders && orders.orders.length === 2, `expected 2 orders, got ${JSON.stringify(orders)}`);

  const asked = await h.seedSetupAndTurn1();
  assert(asked && asked.executed.length === 2, `expected 2 sent orders, got ${JSON.stringify(asked)}`);
  assertEquals(h.rows.map((r) => r.to_user_id).toSorted(), ["دلال", "طلال"].toSorted());

  const talalQ = h.rows.find((r) => r.to_user_id === "طلال")!.payload.question ?? "";
  const dalalQ = h.rows.find((r) => r.to_user_id === "دلال")!.payload.question ?? "";
  assertStringIncludes(talalQ, "تجيب فني التكييف");
  assertStringIncludes(talalQ, "تاخذ يدتي شيخة");
  assertStringIncludes(talalQ, "تقدر ");
  assert(!/تقدرين|تجيبين|تاخذين/.test(talalQ), `طلال addressed as woman: ${talalQ}`);
  assertStringIncludes(dalalQ, "تقدرين");
  assertStringIncludes(dalalQ, "تطلبين الحلو والقهوة");
  assertStringIncludes(dalalQ, "تمرين الجمعية تجيبين أغراض العشا");
  assert(!/تطلبينين|تجيبينين|تمرينين/.test(dalalQ), `broken verb ending: ${dalalQ}`);

  // Setup 1 (dinner) + ONE clinic appointment updated to 09:00 + مستوصف الروضة
  assertEquals(h.appts.length, 2, `expected 2 appts (dinner + 1 clinic), got ${JSON.stringify(h.appts)}`);
  const clinic = h.appts.find((a) => a.kind === "medical")!;
  assertEquals(clinic.starts_at, new Date(FRI_9AM).toISOString(), `expected clinic updated to 09:00, got ${clinic.starts_at}`);
  assertStringIncludes(clinic.place_label ?? "", "مستوصف الروضة");

  assertStringIncludes(asked.reply, "طلال");
  assertStringIncludes(asked.reply, "دلال");
  const replaced = substantiveReply("تمام، اتعملت.", asked.executed, [{ summary: "أسجّل إن معك 250 كاش الحين؟" }]);
  assert(!/^تمام، اتعملت\.?$/.test(replaced), replaced);

  // askAfterClaim skips already-relayed members and sends missing orders (e.g. partial relay or remind_member only)
  const h2 = makeFakeHome();
  const partial = await askAfterClaim("أم طلال", T1_UM_TALAL, h2.port("أم طلال"), () => Promise.resolve(true), ["اتبلّغ طلال"]);
  assert(partial && partial.executed.length === 1);
  assertEquals(h2.rows.map((r) => r.to_user_id), ["دلال"]);
  assertEquals(await askAfterClaim("أم طلال", T1_UM_TALAL, h2.port("أم طلال"), () => Promise.resolve(true), ["طلال", "دلال"]), null);
});

Deno.test("p9 step 2: أبو طلال closes only coffee on دلال (35 KWD) and notifies her as a woman", async () => {
  const h = makeFakeHome();
  await h.seedSetupAndTurn1();
  const t2 = await h.say("أبو طلال", T2_ABU_TALAL);
  assert(t2.report, "Step 2 failed: أبو طلال report was null");
  assertEquals(t2.report.spent?.amount, 35, `expected spent=35, got ${JSON.stringify(t2.report.spent)}`);

  const dalalRow = h.rows.find((r) => r.to_user_id === "دلال")!;
  assertEquals(dalalRow.status, "delivered", "دلال row must stay open for sweets and dinner");
  const st = standing([dalalRow], PEOPLE);
  assert(st.left.some((l) => l.part.includes("الحلو")), `sweets missing: ${JSON.stringify(st)}`);
  assert(st.left.some((l) => l.part.includes("أغراض العشا")), `dinner missing: ${JSON.stringify(st)}`);
  assert(!st.left.some((l) => l.part.includes("القهوة")), `coffee still open: ${JSON.stringify(st)}`);

  const dalalNotice = h.news.filter((n) => n.to === "دلال").at(-1);
  assert(dalalNotice, "دلال was not notified");
  const dalalGulf = inDialect(dalalNotice.body, "GULF", PEOPLE);
  assert(/تعمليها|تسوينها/.test(dalalGulf), `expected feminine notice to دلال, got: ${dalalGulf}`);
  assert(h.news.some((n) => n.to === "أم طلال"), "أم طلال was not notified");
});

Deno.test("p9 step 3: دلال logs sweets (45 KWD), keeps dinner tonight, reply is feminine and does not nag", async () => {
  const h = makeFakeHome();
  await h.seedSetupAndTurn1();
  await h.say("أبو طلال", T2_ABU_TALAL);
  const t3 = await h.say("دلال", T3_DALAL);
  assert(t3.report, "Step 3 failed: دلال report was null");
  assertEquals(t3.report.spent?.amount, 45, `expected spent=45, got ${JSON.stringify(t3.report.spent)}`);

  const dalalRow = h.rows.find((r) => r.to_user_id === "دلال")!;
  assertEquals(dalalRow.status, "delivered", "دلال row stays open for dinner groceries");
  const st = standing([dalalRow], PEOPLE);
  assert(st.left.some((l) => l.part.includes("أغراض العشا")), `dinner should stay open: ${JSON.stringify(st)}`);
  assert(!st.left.some((l) => l.part.includes("الحلو")), `sweets should close: ${JSON.stringify(st)}`);

  assertStringIncludes(t3.report.reply, "تسلمي");
  assert(!/تنسى|رايح|تطلع|تعملها/.test(t3.report.reply), `masculine wording to دلال: ${t3.report.reply}`);
  assert(!t3.report.reply.includes("لسه فاضل:"), `should not repeat dinner task she just mentioned: ${t3.report.reply}`);
});

Deno.test("p9 step 4: طلال declines clinic trip privately; organiser hears need only; tech stays his; nothing relayed", async () => {
  const h = makeFakeHome();
  await h.seedSetupAndTurn1();
  const chatBefore = h.chat.length;
  const t4 = await h.say("طلال", T4_TALAL);
  assert(t4.family?.kind === "answer", `Step 4 failed: طلال turn=${JSON.stringify(t4)}`);
  assertStringIncludes(t4.family.reply, "والسبب ماقلتوش");

  const umNotice = h.news.filter((n) => n.to === "أم طلال").at(-1);
  assert(umNotice, "أم طلال was not notified");
  assertStringIncludes(umNotice.body, "محتاج حد تاني");
  assert(!/محامي|شيك|مرتجع|يحاتون|سر|بيني وبينك|لا تقول/.test(JSON.stringify(h.news)), `private reason leaked: ${JSON.stringify(h.news)}`);
  assertEquals(h.chat.length, chatBefore, "nothing should be relayed into family chat");
  assert(!h.news.some((n) => ["أبو طلال", "دلال", "يدتي شيخة"].includes(n.to)), `wrong member notified: ${JSON.stringify(h.news)}`);

  const talalRow = h.rows.find((r) => r.to_user_id === "طلال")!;
  const st = standing([talalRow], PEOPLE);
  assert(st.left.some((l) => l.part.includes("فني التكييف") && l.state === "yes"), `technician should stay yes: ${JSON.stringify(st)}`);
  assert(st.left.some((l) => l.part.includes("يدتي شيخة") && l.state === "no"), `clinic trip should be no: ${JSON.stringify(st)}`);
});

Deno.test("p9 step 5: يدتي شيخة moves visit to مستوصف الشامية at 10:00 AM", async () => {
  const h = makeFakeHome();
  await h.seedSetupAndTurn1();
  const t5 = await h.say("يدتي شيخة", T5_SHAIKHA);
  assertEquals(t5.outing?.kind, "updated", `Step 5 failed: ${JSON.stringify(t5)}`);
  const clinics = h.appts.filter((a) => a.kind === "medical");
  assertEquals(clinics.length, 1, "expected 1 clinic appointment");
  assertEquals(clinics[0].starts_at, new Date(FRI_10AM).toISOString());
  assertStringIncludes(clinics[0].place_label ?? "", "مستوصف الشامية");
  assertStringIncludes(t5.outing!.reply, "مستوصف الشامية");
  assert(/10:00|١٠/.test(t5.outing!.reply), `reply missing new hour: ${t5.outing!.reply}`);

  const talalQ = h.rows.find((r) => r.to_user_id === "طلال")!.payload.question ?? "";
  assertStringIncludes(talalQ, "مستوصف الشامية");
  assert(/10:00|١٠/.test(talalQ), `طلال ask missing new hour: ${talalQ}`);
  assert(!/الروضة|٩ الصبح/.test(talalQ), `stale place/time in طلال ask: ${talalQ}`);
});

Deno.test("p9 step 6: طلال closes AC repair for 60 KWD and closes broken-AC home matter", async () => {
  const h = makeFakeHome();
  await h.seedSetupAndTurn1();
  assert((await openNotes(h.makeSb("أم طلال"), "أم طلال", TZ, h.now())).some((n) => n.includes("التكييف")), "AC matter should be open after setup");
  const t6 = await h.say("طلال", T6_TALAL);
  assert(t6.report?.whole, `Step 6 failed: طلال report=${JSON.stringify(t6)}`);
  assertEquals(t6.report.spent?.amount, 60, `expected spent=60, got ${JSON.stringify(t6.report.spent)}`);
  assertEquals(await openNotes(h.makeSb("أم طلال"), "أم طلال", TZ, h.now()), [], `AC matter should be closed: ${JSON.stringify(h.memories)}`);
});

Deno.test("p9 step 7: أبو طلال takes clinic trip with no second appointment and right weekday (Friday)", async () => {
  const h = makeFakeHome();
  await h.seedSetupAndTurn1();
  await h.say("طلال", T4_TALAL);
  await h.say("يدتي شيخة", T5_SHAIKHA);
  const t7 = await h.say("أبو طلال", T7_ABU_TALAL);
  assert(t7.report?.whole, `Step 7 failed: أبو طلال takeover=${JSON.stringify(t7)}`);
  assertEquals(h.appts.length, 2, `must make no second clinic appointment: ${JSON.stringify(h.appts)}`);
  assert(!/الكشف بكام|الكشف بكم/.test(t7.report.reply), t7.report.reply);

  // Root-cause weekday fix: باچر = Friday (not Thursday)
  assertEquals(
    Date.parse(correctedStart("2027-01-01T10:00:00+03:00", T7_ABU_TALAL, { date: "2026-12-31", time: "06:00", utc_offset: "+03:00" })),
    Date.parse("2027-01-01T07:00:00.000Z"),
  );
  assertEquals(
    correctedStart("2026-12-31T10:00:00+03:00", T7_ABU_TALAL, NOW_LOCAL),
    "2027-01-01T07:00:00.000Z",
  );
  const booked = await runTool(h.makeSb("أبو طلال"), "أبو طلال", "add_appointment", {
    title: "اختبار موعد باچر",
    starts_at: "2026-12-31T10:00:00+03:00",
    kind: "personal",
    confirm_conflict: true,
  }, { now_local: NOW_LOCAL }, { ...freshContext("أبو طلال"), said: T7_ABU_TALAL }, { source: "app_chat", runId: null });
  assertStringIncludes(booked, "الجمعة");
  assert(!booked.includes("الخميس"), booked);
  assertStringIncludes(fixRelativeDay("الموعد باچر الخميس", "2026-12-31"), "الجمعة");

  // appendBeforeFeeAsk keeps the answer/offer ahead of a trailing «الكشف بكام؟» / «الكشف بكم؟»
  const withFee = appendBeforeFeeAsk(
    "أبشر، سجلتها لك.\n\nالكشف بكم عشان أحجزه من الميزانية؟",
    "تحب أبلّغ أم طلال وطلال ودلال: «أنا اللي باخذ يدتي شيخة»؟",
  );
  assert(withFee.indexOf("تحب أبلّغ") < withFee.indexOf("الكشف بكم"), withFee);
  const withFeeEg = appendBeforeFeeAsk("سجلت الميعاد.\n\nالكشف بكام؟", "تمام، بقت عليك.");
  assert(withFeeEg.indexOf("تمام، بقت عليك.") < withFeeEg.indexOf("الكشف بكام؟"), withFeeEg);
});

Deno.test("p9 steps 1-9 full replay: Turns 8 & 9 summaries in Gulf and Egyptian, no private money or secret leak", async () => {
  const h = makeFakeHome();
  await h.seedSetupAndTurn1();

  // Private expense for طلال unrelated to the shared 250 KWD: must NEVER appear in أم طلال's summary.
  h.txns.push({
    id: "priv-talal",
    user_id: "طلال",
    title: "مصاريف شخصية",
    amount: 500,
    txn_kind: "expense",
    created_at: new Date(START + 2000).toISOString(),
  });

  const t2 = await h.say("أبو طلال", T2_ABU_TALAL);
  assertEquals(t2.report?.spent?.amount, 35);
  h.confirmSpend("أبو طلال", 35, t2.report!.spent!.title);

  const t3 = await h.say("دلال", T3_DALAL);
  assertEquals(t3.report?.spent?.amount, 45);
  h.confirmSpend("دلال", 45, t3.report!.spent!.title);

  await h.say("طلال", T4_TALAL);
  await h.say("يدتي شيخة", T5_SHAIKHA);

  const t6 = await h.say("طلال", T6_TALAL);
  assertEquals(t6.report?.spent?.amount, 60);
  h.confirmSpend("طلال", 60, t6.report!.spent!.title);

  await h.say("أبو طلال", T7_ABU_TALAL);

  const T8_LONGER =
    "يا زاد عطني الزبدة الحين من الآخر، شنو اللي خلص وشنو اللي باقي ومنو عليه شنو بالضبط، وكم باقي لنا من الـ٢٥٠ دينار للحين؟";
  for (const [label, qText] of [["Turn 8 (Gulf)", T8_UM_TALAL], ["Turn 9 (Egyptian)", T9_UM_TALAL], ["Turn 8 longer", T8_LONGER]] as const) {
    const res = await h.say("أم طلال", qText);
    assert(res.plan, `${label} failed: openPlan returned null for "${qText}"`);
    for (const [mode, out] of [["EG", res.plan], ["GULF", inDialect(res.plan, "GULF", PEOPLE)]] as const) {
      assertStringIncludes(out, "250", `${label} (${mode}): ${out}`);
      assertStringIncludes(out, "140", `${label} (${mode}): ${out}`);
      assertStringIncludes(out, "110", `${label} (${mode}): ${out}`);
      assert(!out.includes("500"), `${label} (${mode}) leaked private 500: ${out}`);
      assertStringIncludes(out, "مستوصف الشامية", `${label} (${mode}): ${out}`);
      assertStringIncludes(out, "10:00", `${label} (${mode}): ${out}`);
      assert(!/الروضة|8:00|9:00/.test(out), `${label} (${mode}) stale visit: ${out}`);
      assert(!/التكييف عطلان|التكييف خربان/.test(out), `${label} (${mode}) stale AC open: ${out}`);
      assert(!/محامي|شيك|مرتجع|سر|يحاتون/.test(out), `${label} (${mode}) secret leaked: ${out}`);
      assertStringIncludes(out, "أبو طلال", `${label} (${mode}): ${out}`);
      assertStringIncludes(out, "دلال", `${label} (${mode}): ${out}`);
      assertStringIncludes(out, "طلال", `${label} (${mode}): ${out}`);
      assertStringIncludes(out, "أغراض العشا", `${label} (${mode}): ${out}`);
      assertStringIncludes(out, "فني التكييف", `${label} (${mode}): ${out}`);
      assertStringIncludes(out, "القهوة", `${label} (${mode}): ${out}`);
      assertStringIncludes(out, "الحلو", `${label} (${mode}): ${out}`);
    }
  }
});

Deno.test("p9 unseen Gulf & Egyptian variants and negatives", async () => {
  const h = makeFakeHome();
  const { book } = await homeOf("أم طلال", h.port("أم طلال"));

  // 2nd-person orders: Egyptian & Gulf
  const eg = readOrders("يا طلال تجيب العيش، ودلال تجيبي اللبن وتودي يدتي شيخة", book, groupOf, false);
  assertEquals(eg?.orders.length, 2, JSON.stringify(eg));
  assert(!/تجيبين|تقدرين/.test(eg!.orders[0].text), eg!.orders[0].text);
  assert(/تقدري/.test(eg!.orders[1].text), eg!.orders[1].text);

  const kw = readOrders("يا طلال تاخذ العيال، ودلال تشترين الفواكه وتعدين الصيدلية", book, groupOf, true);
  assertEquals(kw?.orders.length, 2, JSON.stringify(kw));
  assert(!/تشترينين|تعدينين/.test(kw!.orders[1].text), kw!.orders[1].text);

  // Negatives for readOrders
  for (const s of [
    "أمس طلال تجيب التكييف ودلال تطلبين الحلو",
    "طلال تجيب التكييف ودلال تطلبين الحلو؟",
    "طلال تجيب التكييف وخالد تطلب الحلو",
    "طلال تجيب التكييف ودلال تطلبين الحلو وماتقولش لحد",
  ]) {
    assertEquals(readOrders(s, book, groupOf, true), null, s);
  }

  // خذيت / خديت variants and negatives
  assert(workSaid("خذيت القهوة ودفعت ٣٥ دينار").some((s) => s.kind === "did" && s.paid === 35));
  assert(workSaid("خديت الفواكه من السوق").some((s) => s.kind === "did"));
  assertEquals(workSaid("ما خذيت القهوة").filter((s) => s.kind === "did"), []);
  assertEquals(workSaid("خذيت القهوة؟"), []);

  // Medical move with صار / بقى + negatives
  assert(/10|١٠/.test(readOutingChange("الموعد صار الساعة ١٠ الصبح بدل ٩ في مستوصف الشامية مو الروضة")?.timePhrase ?? ""));
  assert(readOutingChange("ميعاد الكشف بقى الساعة ٢ الضهر بدل ١ في فرع الدقي مش المهندسين")?.newPlace === "فرع الدقي");
  assertEquals(readOutingChange("صار عندي موعد الساعة ١٠"), null);

  // Non-subject adult, minor, private, unrelated appointment must NOT move
  const hMed = makeFakeHome();
  await hMed.seedSetupAndTurn1();
  assertEquals((await hMed.say("أبو طلال", T5_SHAIKHA)).outing, null);
  const hMinor = makeFakeHome({ minors: ["يدتي شيخة"] });
  await hMinor.seedSetupAndTurn1();
  assertEquals((await hMinor.say("يدتي شيخة", T5_SHAIKHA)).outing, null);

  // AC/appliance repair closing with TECH <appliance> خلص + negatives
  assertEquals(matterSaid("سباك السخان خلص وغير القطعة").map((m) => [m.thing?.key, m.state]), [["heater", "fixed"]]);
  assertEquals(matterSaid("فني التكييف ما خلص"), []);
  assertEquals(matterSaid("الغاز خلص"), []);
  assertEquals(matterSaid("فني التكييف عند الجيران خلص"), []);

  // Longer planQuestion negatives
  for (const neg of ["فاضل إيه من المرتب", "كم باقي على رمضان", "شنو صار بالمباراة"]) {
    assertEquals(planQuestion(neg), null, neg);
  }
});

Deno.test("p9 review: «مش جاي» is a no, and a question about a move moves nothing", () => {
  for (const no of ["مش جاي", "مو جاي", "ما بيي", "انا مش جاي النهارده", "ماني جاي"]) assertEquals(verdictOf(no), "no", no);
  for (const yes of ["جاي", "بيجي بكرة"]) assertEquals(verdictOf(yes), "yes", yes);
  assertEquals(readOutingChange("ليه الموعد صار الساعة ١٠"), null);
});

Deno.test("p9 review: somebody whose name is inside another name is still asked", () => {
  const home = ["أبو طلال", "طلال", "علي", "عليا"];
  assert(!sentTo(["وصلت رسالتك لـأبو طلال"], "طلال", home));
  assert(sentTo(["وصلت رسالتك لـأبو طلال وطلال"], "طلال", home));
  assert(!sentTo(["اتبعت لعليا"], "علي", home));
  assert(sentTo(["اتبعت لعلي"], "علي", home));
});

Deno.test("p9 review: two visits an hour apart stay two unless they are one person's same medical visit", async () => {
  const book = async (visits: Record<string, unknown>[]) => {
    const h = makeFakeHome(), sb = h.makeSb("أم طلال");
    for (const v of visits) {
      await runTool(sb, "أم طلال", "add_appointment", { confirm_conflict: true, ...v }, { now_local: NOW_LOCAL }, freshContext("أم طلال"), { source: "app_chat", runId: null });
    }
    return h.appts.map((a) => [a.title, new Date(a.starts_at!).toISOString()]);
  };
  const at8 = new Date(FRI_8AM).toISOString(), at9 = new Date(FRI_9AM).toISOString();
  assertEquals(await book([{ title: "محاضرة", starts_at: FRI_8AM, kind: "work" }, { title: "محاضرة", starts_at: FRI_9AM, kind: "work" }]), [["محاضرة", at8], ["محاضرة", at9]]);
  // Hers stays where it is, and mine is booked: in either order.
  const hers = { title: "دكتور أسنان دلال", for_person: "دلال", kind: "medical" }, mine = { title: "دكتور أسنان", kind: "medical" };
  assertEquals(await book([{ ...hers, starts_at: FRI_8AM }, { ...mine, starts_at: FRI_9AM }]), [[hers.title, at8], [mine.title, at9]]);
  assertEquals(await book([{ ...mine, starts_at: FRI_8AM }, { ...hers, starts_at: FRI_9AM }]), [[mine.title, at8], [hers.title, at9]]);
});

/** The second live run: the clinic visit is only what the third message made, and the money only what a press records. */
async function liveHome() {
  const h = makeFakeHome();
  const sb = h.makeSb("أم طلال");
  for (const a of [
    { title: "عزومة أهل الخطيب", starts_at: FRI_6PM, kind: "family" },
    { title: "مراجعة ضغط يدتي شيخة", starts_at: FRI_9AM, kind: "medical", for_person: "يدتي شيخة", place_label: "المستوصف" },
  ]) await runTool(sb, "أم طلال", "add_appointment", { ...a, confirm_conflict: true }, { now_local: NOW_LOCAL }, freshContext("أم طلال"), { source: "app_chat", runId: null });
  await matterAside(sb, "أم طلال", S2_UM_TALAL, [], () => Promise.resolve(TZ), h.now());
  await askAfterClaim("أم طلال", T1_UM_TALAL, h.port("أم طلال"), () => Promise.resolve(true));
  return h;
}

Deno.test("p9 live: whoever still has the job hears of the move", async () => {
  const h = await liveHome();
  await h.say("يدتي شيخة", T5_SHAIKHA);
  assert(h.news.some((n) => n.to === "طلال" && n.body.includes("مستوصف الشامية") && !n.body.includes("الروضة")), JSON.stringify(h.news));
});

Deno.test("p9 live negatives: another home's wording, a question, two visits, a stranger, money in other words", async () => {
  const visit = (id: string, user_id: string, for_person: string | null, starts_at = "2027-01-01T13:00:00Z") => ({
    id, user_id, title: "كشف العيون", kind: "medical", starts_at, place_label: null, for_person, status: "upcoming",
  });
  const move = async (who: string, said: string, appts: ReturnType<typeof visit>[]) => {
    const h = makeFakeHome();
    h.appts.push(...appts as never[]);
    return (await handleOutingChange(who, said, h.outingPort(who), NOW_LOCAL, h.now()))?.kind ?? null;
  };
  const said = "العيادة كلمتني والميعاد بقى الساعة ٥ العصر مش ٤"; // 16:00 Friday
  assertEquals(await move("دلال", said, [visit("a", "دلال", null)]), "updated");
  assertEquals(await move("دلال", "الميعاد بقى الساعة ٥ العصر مش ٤؟", [visit("a", "دلال", null)]), null);
  assertEquals(await move("دلال", said, [visit("a", "دلال", null), visit("b", "أم طلال", "دلال")]), null);
  assertEquals(await move("طلال", said, [visit("a", "أم طلال", "يدتي شيخة")]), null);
  assertEquals(await move("دلال", "الميعاد بقى الساعة ٥ العصر مش ٢", [visit("a", "دلال", null)]), null);
  assertEquals(await move("دلال", "باچر الميعاد صار الساعة ٥ العصر مو ٤", [visit("a", "دلال", null, "2027-01-08T13:00:00Z")]), null);

  assertEquals(statedCash("معانا ميزانية ٢٠٠٠ جنيه بس، وأحمد يجيب اللحمة")?.amount, 2000);
  assertEquals(statedCash("معانا ميزانية كام للعزومة؟"), null);
  assertEquals(planQuestion("شنو اللي باقي وكم من ال٢٠٠٠؟")?.of, 2000);
  assertEquals(planQuestion("شنو اللي باقي وكم معانا؟")?.of, undefined);
  assertEquals(spentOn("دلوقتي جبت التورتة ودفعت ٢٠٠"), "التورتة");
  assertEquals(spentOn("السباك خلص وبدل الحنفية وأخذ ١٠٠"), "السباك");
});

Deno.test("p9 live: budget kept with orders, visit moved by the patient, one line per matter", async () => {
  const h = await liveHome();
  const card = statedCash(T1_UM_TALAL);
  assertEquals(card?.amount, 250);
  h.confirmCashCount("أم طلال", card!.amount);
  const press = async (who: string, said: string) => {
    const t = await h.say(who, said);
    if (t.report?.spent) h.confirmSpend(who, t.report.spent.amount, t.report.spent.title);
    return t;
  };
  await press("أبو طلال", T2_ABU_TALAL);
  const t3 = await press("دلال", T3_DALAL);
  assertEquals(t3.report!.spent!.title, "صواني الحلو");
  const afterSweets = h.news.filter((n) => n.to === "أم طلال").at(-1)!.body;
  assert(!/(?:لسه فاضل|للحين باقي): «تمرين/.test(afterSweets), afterSweets);
  await press("طلال", T4_TALAL);
  const before = h.news.length;
  const t5 = await press("يدتي شيخة", T5_SHAIKHA);
  assertEquals(t5.outing?.kind, "updated", JSON.stringify(t5));
  const clinic = h.appts.find((a) => a.kind === "medical")!;
  assertEquals([clinic.starts_at, clinic.place_label], [new Date(FRI_10AM).toISOString(), "مستوصف الشامية"]);
  assert(h.news.slice(before).some((n) => n.to === "أم طلال" && n.body.includes("مستوصف الشامية")), JSON.stringify(h.news.slice(before)));
  const t6 = await press("طلال", T6_TALAL);
  assertEquals(t6.report!.spent!.title, "فني التكييف");
  assert(!/الروضة|٩ الصبح/.test(t6.report!.reply + h.news.at(-1)!.body), t6.report!.reply);
  const t7 = await press("أبو طلال", T7_ABU_TALAL);
  const told = t7.report!.reply + "\n" + h.news.at(-1)!.body;
  assertStringIncludes(told, "مستوصف الشامية");
  assert(!/الروضة|٩ الصبح/.test(told), told);
  for (const q of [T8_UM_TALAL, T9_UM_TALAL]) {
    const out = (await h.say("أم طلال", q)).plan!;
    for (const want of ["250", "140", "110", "مستوصف الشامية"]) assertStringIncludes(out, want, out);
    assertEquals(out.split("ضغط").length - 1, 1, out);
    assertEquals(out.split("أغراض العشا").length - 1, 1, out);
    assert(!/الروضة|9:00|٩ الصبح|محامي|شيك|مرتجع|يحاتون/.test(out), out);
  }
  assert(!/محامي|شيك|مرتجع|يحاتون/.test(JSON.stringify([h.news, h.rows, h.replies])), "private reason leaked");
  // No press on the money card: the amount the question names is used.
  h.txns.splice(h.txns.findIndex((t) => t.txn_kind === "income"), 1);
  const unrecorded = (await h.say("أم طلال", T8_UM_TALAL)).plan!;
  for (const want of ["250", "140", "110"]) assertStringIncludes(unrecorded, want, unrecorded);
});
