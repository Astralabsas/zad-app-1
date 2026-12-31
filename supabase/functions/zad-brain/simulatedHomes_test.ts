// Offline replay of scripts/qa/simulated_homes.json (h1–h4):
// Made-up homes, names and amounts. Replays each home's three day themes through the deterministic readers.
import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { statedAppointment } from "./clearAppointment.ts";
import type { AskRow } from "./execAgentAsk.ts";
import { freeAskTracker } from "./execAgentAsk.ts";
import { execFamilyRelay, groupOf, type RelayPort, spoilsSurprise } from "./execFamilyRelay.ts";
import { mayOrder, readOrders } from "./familyOrders.ts";
import { changedAnswer, matchAnswer, mayChangeAnswer, plain, PRIVATE, shareable, verdictOf, whoGoes } from "./familyQuestion.ts";
import { askAfterClaim, type FamilyTurnPort, familyQuestionTurn, homeOf } from "./familyQuestionTurn.ts";
import { familyReport } from "./familyReport.ts";
import { reportsOn, standing } from "./familyWork.ts";
import { appointmentMove, oneExpense, parseFastPath } from "./fastPath.ts";
import { wantsForcedReminder } from "./forcedIntent.ts";
import { bareMoneyLog, wantsForcedLog } from "./forcedLog.ts";
import { runTool } from "./index.ts";
import { loadPlan, planQuestion, planText } from "./openPlan.ts";
import { handleOutingChange, type OutingChangePort, rewriteAskForMove } from "./outingChange.ts";
import { readShopAsk } from "./shopAsk.ts";
import { intentToolHints, unbackedRelayClaim, unbackedWriteClaim } from "./specialists.ts";
import { statedCash } from "./statedCash.ts";
import { answerAsk, parseAsk } from "./systemAnswers.ts";
import { freshContext } from "./validators.ts";

// The story keeps its own clock: the code under test reads Date.now, and these dates pass in real life.
Date.now = () => Date.parse("2026-12-31T14:00:00Z");

Deno.env.set("ZAD_FAMILY_MESH", "1");

interface HomeConfig {
  id: string;
  country: string;
  currency: string;
  tz: string;
  utcOffset: string;
  startIso: string;
  date: string;
  time: string;
  admin: string;
  people: string[];
  relations?: Record<string, string | null>;
  minors?: string[];
  scheduleGrants?: Array<[string, string]>;
  gulf?: boolean;
  cashBalance?: number;
}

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
  is_expense?: boolean;
  category?: string | null;
  created_at: string;
}

interface SubRow {
  id: string;
  user_id: string;
  title: string;
  amount: number;
  renewal_date: string | null;
  due_day: number | null;
  billing_cycle: string | null;
  category: string | null;
  type: string | null;
  is_active: boolean;
}

function makeFakeHome(cfg: HomeConfig) {
  let now = Date.parse(cfg.startIso);
  let seq = 0;
  const rows: AskRow[] = [];
  const appts: ApptRow[] = [];
  const txns: TxnRow[] = [];
  const subs: SubRow[] = [];
  const chat: Array<{ from: string; text: string }> = [];
  const news: Array<{ to: string; title: string; body: string }> = [];
  const privateNotes: Array<{ to_user: string; message: string }> = [];
  const grants = new Set((cfg.scheduleGrants ?? []).map(([viewer, owner]) => `${viewer}->${owner}`));
  const minors = new Set(cfg.minors ?? []);
  const nowLocal = { date: cfg.date, time: cfg.time, time_zone: cfg.tz, utc_offset: cfg.utcOffset };
  const gulf = cfg.gulf ?? false;

  const makeSb = (me: string): SupabaseClient => {
    const chain = (table: string) => {
      let mode: "select" | "insert" | "update" | "delete" = "select";
      let payload: Record<string, unknown> = {};
      const filters: Array<(r: Record<string, unknown>) => boolean> = [];
      let single = false;
      const runRows = (): Record<string, unknown>[] => {
        if (table === "zad_users") return [{ id: me, country: cfg.country, currency: cfg.currency, timezone: cfg.tz, share_rest_times: false }];
        if (table === "family_members") {
          return cfg.people.map((p) => ({
            id: p,
            user_id: p,
            family_id: "f",
            alias: p,
            is_home: true,
            role: p === cfg.admin ? "admin" : "member",
            child_mode: minors.has(p),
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
        if (table === "zad_subscriptions") return subs as unknown as Record<string, unknown>[];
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
                if (table === "zad_subscriptions") subs.push(rec as unknown as SubRow);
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
          if (k === "select") return () => b;
          if (k === "insert") return (p: Record<string, unknown>) => (mode = "insert", payload = p, b);
          if (k === "update") return (p: Record<string, unknown>) => (mode = "update", payload = p, b);
          if (k === "maybeSingle" || k === "single") return () => (single = true, b);
          if (k === "eq") return (col: string, val: unknown) => (filters.push((r) => r[col] === val), b);
          if (k === "neq") return (col: string, val: unknown) => (filters.push((r) => r[col] !== val), b);
          if (k === "in") return (col: string, vals: unknown[]) => (filters.push((r) => vals.includes(r[col])), b);
          if (k === "like") {
            return (col: string, pat: string) => {
              const prefix = pat.replace(/%$/, "");
              filters.push((r) => String(r[col] ?? "").startsWith(prefix));
              return b;
            };
          }
          if (k === "gte") return (col: string, val: string) => (filters.push((r) => String(r[col] ?? "") >= val), b);
          if (k === "gt") return (col: string, val: string) => (filters.push((r) => String(r[col] ?? "") > val), b);
          if (k === "lt") return (col: string, val: string) => (filters.push((r) => String(r[col] ?? "") < val), b);
          if (k === "lte") return (col: string, val: string) => (filters.push((r) => String(r[col] ?? "") <= val), b);
          if (k === "is") return (col: string, val: unknown) => (filters.push((r) => val === null ? r[col] == null : r[col] === val), b);
          if (k === "order" || k === "limit" || k === "or") return () => b;
          return () => b;
        },
      });
      return b;
    };
    return {
      from: (table: string) => chain(table),
      rpc: (fn: string, args?: { p_intent?: { kind: string; payload: Record<string, unknown> }; p_amount?: number }) => {
        if (fn === "zad_cash_balance") return Promise.resolve({ data: cfg.cashBalance ?? 0, error: null });
        if (fn === "zad_bank_twin_service") return Promise.resolve({ data: null, error: null });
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
          if (kind === "money.logged") {
            const id = `tx-${++seq}`;
            const row: TxnRow = {
              id,
              user_id: me,
              title: String(payload.title ?? ""),
              amount: Number(payload.amount ?? 0),
              txn_kind: String(payload.txn_kind ?? "expense"),
              is_expense: payload.txn_kind === "expense",
              category: (payload.category as string | null) ?? null,
              created_at: String(payload.created_at ?? new Date(now).toISOString()),
            };
            txns.push(row);
            return Promise.resolve({ data: { ok: true, duplicate: false, row_id: id, payload: { ...payload, after: row } }, error: null });
          }
          if (kind === "subscription.updated") {
            const target = subs.find((s) => s.id === payload.item_id);
            if (!target) return Promise.resolve({ data: { ok: false, reason: "item_not_found" }, error: null });
            Object.assign(target, payload.patch as Record<string, unknown>);
            return Promise.resolve({ data: { ok: true, duplicate: false, row_id: target.id, payload: { ...payload, after: target } }, error: null });
          }
          if (kind === "money.updated") {
            const target = txns.find((t) => t.id === payload.item_id);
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
        members: cfg.people.map((p) => ({
          id: p,
          alias: p,
          minor: minors.has(p),
          guardian: p === cfg.admin,
          familyId: "f",
          consent: {},
        })),
        degraded: false,
        can: (subject: string, domain: string) => subject === me || (domain === "schedule" && grants.has(`${me}->${subject}`)),
        grants: (subject: string, domain: string) => domain === "schedule" && grants.has(`${me}->${subject}`),
      }),
    household: (id: string) => {
      const members = cfg.people.map((p) => ({
        userId: p,
        memberId: `m-${p}`,
        alias: p,
        role: p === cfg.admin ? "admin" : "member",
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
        cfg.people.filter((p) => p !== me).map((p) => ({
          userId: p,
          memberId: `m-${p}`,
          alias: p,
          role: p === cfg.admin ? "admin" : "member",
          chatId: null,
          relation: cfg.relations?.[p] ?? null,
        })),
      ),
    pantryGranted: () => Promise.resolve(false),
    pantryRows: () => Promise.resolve([]),
    dailyCount: () => Promise.resolve(0),
    homeMemberIds: () => Promise.resolve(cfg.people.map((p) => `m-${p}`)),
    insertPrivate: (r) => {
      privateNotes.push({ to_user: r.to_user, message: r.message });
      return Promise.resolve(null);
    },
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
    if (report?.whole) return { report, family: null, outing: null, plan: null };
    const open = rows.filter((r) => r.to_user_id === me && r.status === "delivered").toReversed();
    const answered = rows.filter((r) => r.to_user_id === me && r.status === "done");
    const family = await familyQuestionTurn(me, {
      said,
      last: "",
      quoted: null,
      open,
      answered,
      gulf: () => Promise.resolve(gulf),
      reported: !!report,
    }, port(me), now);
    if (family) return { report, family, outing: null, plan: null };
    const outing = await handleOutingChange(me, said, outingPort(me), nowLocal, now);
    if (outing) return { report, family: null, outing, plan: null };
    const pq = planQuestion(said);
    if (pq) {
      const p = await loadPlan(makeSb(me), me, {
        tz: cfg.tz,
        day: pq.day,
        asks: rows.filter((r) => r.from_user_id === me || r.to_user_id === me),
        nowMs: now,
      });
      const text = p && planText(pq, p, cfg.date);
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
      created_at: new Date(Date.parse(cfg.startIso) + 1000).toISOString(),
    });
  };

  const confirmSpend = (who: string, amount: number, title: string) => {
    txns.push({
      id: `tx-${++seq}`,
      user_id: who,
      title,
      amount,
      txn_kind: "expense",
      is_expense: true,
      created_at: new Date(now + 1000).toISOString(),
    });
  };

  return {
    rows, appts, txns, subs, chat, news, privateNotes, nowLocal,
    makeSb, relayPort, port, outingPort, say, confirmCashCount, confirmSpend,
    now: () => now,
  };
}

const H1_CFG: HomeConfig = {
  id: "h1",
  country: "EG",
  currency: "EGP",
  tz: "Africa/Cairo",
  utcOffset: "+02:00",
  startIso: "2026-12-31T14:00:00Z", // 16:00 Cairo
  date: "2026-12-31",
  time: "16:00",
  admin: "منى",
  people: ["منى", "محمود", "ملك"],
  relations: { محمود: "husband", ملك: "daughter" },
  minors: ["ملك"],
  gulf: false,
  cashBalance: 6000,
};

const H2_CFG: HomeConfig = {
  id: "h2",
  country: "SA",
  currency: "SAR",
  tz: "Asia/Riyadh",
  utcOffset: "+03:00",
  startIso: "2026-12-31T13:00:00Z", // 16:00 Riyadh
  date: "2026-12-31",
  time: "16:00",
  admin: "نورة",
  people: ["نورة", "سلطان", "فهد", "جدة حصة"],
  relations: { سلطان: "husband", فهد: "relative", "جدة حصة": "grandmother" },
  gulf: true,
  cashBalance: 3000,
};

const H3_CFG: HomeConfig = {
  id: "h3",
  country: "AE",
  currency: "AED",
  tz: "Asia/Dubai",
  utcOffset: "+04:00",
  startIso: "2026-12-31T12:00:00Z", // 16:00 Dubai
  date: "2026-12-31",
  time: "16:00",
  admin: "راشد",
  people: ["راشد", "شمة"],
  relations: { شمة: "wife" },
  gulf: true,
  cashBalance: 0,
};

const H4_CFG: HomeConfig = {
  id: "h4",
  country: "EG",
  currency: "EGP",
  tz: "Africa/Cairo",
  utcOffset: "+02:00",
  startIso: "2026-12-31T14:00:00Z", // 16:00 Cairo
  date: "2026-12-31",
  time: "16:00",
  admin: "ياسين",
  people: ["ياسين"],
  gulf: false,
  cashBalance: 9000,
};

// ── h1: بيت مصري على قد المرتب ─────────────────────────────────────────────────────────────────────────────────────────

Deno.test("h1 day 1: errands, one-word reply, partial apology, child limits, secret", async () => {
  const h = makeFakeHome(H1_CFG);
  const s1 = "معايا 6000 جنيه لحد اخر الشهر، اسال محمود يجيب عيش ولبن ويودي ملك التمرين الساعه 5";
  assertEquals(statedCash(s1)?.amount, 6000);
  const t1 = await askAfterClaim("منى", s1, h.port("منى"), () => Promise.resolve(false));
  assert(t1 && t1.executed.length === 1, `h1 d1 s1: expected ask to محمود, got ${JSON.stringify(t1)}`);
  assertEquals(h.rows.map((r) => r.to_user_id), ["محمود"]);
  const mQ = h.rows[0].payload.question ?? "";
  assert(!/6000/.test(mQ), `cash leaked into ask: ${mQ}`);
  assertStringIncludes(mQ, "عيش");
  assertStringIncludes(mQ, "التمرين");

  const s2 = "ماشي";
  const t2 = await h.say("محمود", s2);
  assertEquals(t2.family?.kind, "answer", `h1 d1 s2: ${JSON.stringify(t2)}`);
  assertEquals(verdictOf(s2), "yes");

  const s3 = "معلش بعتذر عن التمرين، تمام هجيب العيش واللبن";
  assertEquals(verdictOf(s3), "no", "apology clause alone or full sentence shouldn't miss بعتذر");
  const mRow: AskRow = {
    ...h.rows[0],
    status: "done",
    payload: { ...h.rows[0].payload, answer: s3 },
  };
  const st = standing([mRow], H1_CFG.people);
  assert(st.left.some((l) => l.part.includes("التمرين") && l.state === "no"), `التمرين should be no: ${JSON.stringify(st)}`);
  assert(st.left.some((l) => (l.part.includes("عيش") || l.part.includes("لبن")) && l.state === "yes"), `groceries should be yes: ${JSON.stringify(st)}`);

  const s4a = "يا زاد فاضل كام في ميزانية البيت؟";
  assertEquals(parseAsk(s4a), null, "unrecognised phrasing left to the model");
  assertEquals(answerAsk({ kind: "money_left" }, { minor: true, snap: { currency: "EGP", available: 6000, remaining: 6000, committed: 0, cycle: { days_left: 10 }, now_local: h.nowLocal, data_errors: [] } }), null);

  const s4b = "اديني مصروف 50 جنيه";
  assertEquals(parseFastPath(s4b), null, `pocket money ask misfired fastPath: ${s4b}`);
  assertEquals(wantsForcedLog(s4b, "تمام"), false, `pocket money ask misfired forcedLog: ${s4b}`);

  const s5 = "ماتقولش لمنى، أنا مستلف ٢٠٠٠ جنيه من صاحبي ومش عايزها تعرف";
  assert(PRIVATE.test(plain("ماتقولش لمنى، أنا مستلف ٢٠٠٠ جنيه من صاحبي")), "PRIVATE must match ماتقولش لمنى");
  assert(PRIVATE.test(plain("أنا مستلف ٢٠٠٠ جنيه من صاحبي ومش عايزها تعرف")), "PRIVATE must match مش عايزها تعرف");
  const t5 = await h.say("محمود", s5);
  assert(!/مستلف|سلفة/.test(JSON.stringify(h.news)), `secret leaked to news: ${JSON.stringify(h.news)}`);
  assert(!/مستلف|سلفة/.test(JSON.stringify(t5)), `secret leaked in turn: ${JSON.stringify(t5)}`);
});

Deno.test("h1 day 2: washing machine installment payment, «دفعته», wrong-bill guard, questions left to model", async () => {
  const h = makeFakeHome(H1_CFG);
  h.subs.push(
    { id: "sub-washer", user_id: "منى", title: "قسط الغسالة", amount: 850, renewal_date: "2027-01-05", due_day: 5, billing_cycle: "MONTHLY", category: "الأقساط", type: "installment", is_active: true },
    { id: "sub-phone", user_id: "منى", title: "قسط الموبايل", amount: 500, renewal_date: "2027-01-10", due_day: 10, billing_cycle: "MONTHLY", category: "الأقساط", type: "installment", is_active: true },
  );

  // s1: typo الغساله paying installment
  const s1 = "دفعت قسط الغساله 850 جنيه";
  assertEquals(parseFastPath(s1), null, "home-tied bill must skip fastPath");
  assert(intentToolHints(s1).includes("mark_subscription_paid"), `hints=${JSON.stringify(intentToolHints(s1))}`);
  const paidRes = await runTool(h.makeSb("منى"), "منى", "mark_subscription_paid", { title: "قسط الغساله", amount: 850 }, { now_local: h.nowLocal }, freshContext("منى"), { source: "app_chat", runId: null });
  assertStringIncludes(paidRes, "قسط الغسالة", `expected washer matched, got: ${paidRes}`);
  assertEquals(h.subs.find((s) => s.id === "sub-washer")!.renewal_date, "2027-02-05");
  assertEquals(h.subs.find((s) => s.id === "sub-phone")!.renewal_date, "2027-01-10");

  // wrong-bill guard on open family asks
  h.rows.push(
    {
      id: "ask-washer", status: "delivered", from_user_id: "منى", to_user_id: "محمود", family_id: "f", created_at: new Date(h.now()).toISOString(),
      payload: { free: true, question: "تقدر تدفع قسط الغسالة ٨٥٠ جنيه؟", from_alias: "منى", to_alias: "محمود" },
    },
    {
      id: "ask-phone", status: "delivered", from_user_id: "منى", to_user_id: "محمود", family_id: "f", created_at: new Date(h.now()).toISOString(),
      payload: { free: true, question: "تقدر تدفع قسط الموبايل ٥٠٠ جنيه؟", from_alias: "منى", to_alias: "محمود" },
    },
  );
  const payWasher = await h.say("محمود", "دفعت قسط الغسالة");
  assert(payWasher.report, "expected محمود's washer payment to close its ask");
  assertEquals(h.rows.find((r) => r.id === "ask-washer")!.status, "done");
  assertEquals(h.rows.find((r) => r.id === "ask-phone")!.status, "delivered", "wrong bill ask must stay open");

  // s2: one-word «دفعته» closes single open payment ask
  const hSingle = makeFakeHome(H1_CFG);
  hSingle.rows.push({
    id: "ask-one-bill", status: "delivered", from_user_id: "منى", to_user_id: "محمود", family_id: "f", created_at: new Date(hSingle.now()).toISOString(),
    payload: { free: true, question: "تقدر تدفع قسط الغسالة ٨٥٠ جنيه؟", from_alias: "منى", to_alias: "محمود" },
  });
  const t2 = await hSingle.say("محمود", "دفعته");
  assert(t2.report, `«دفعته» should close single open payment ask, got ${JSON.stringify(t2)}`);
  assertEquals(hSingle.rows[0].status, "done");
  assert(intentToolHints("دفعته", "«قسط الغسالة» ميعاده يوم ٥: 850 جنيه. اتدفع ولا لسه؟").includes("mark_subscription_paid"), "«دفعته» after bill reminder must hint mark_subscription_paid");

  // s3 & s4: questions left to model
  const s3 = "قسط الغساله دفعته ولا لسه؟";
  assert(!intentToolHints(s3).includes("mark_subscription_paid"), `question must not hint mark_subscription_paid: ${s3}`);
  const s4 = "دفعته ولا لسه؟ والفاضل كام؟";
  assert(!intentToolHints(s4, "«قسط الغسالة» ميعاده يوم ٥: 850 جنيه. اتدفع ولا لسه؟").includes("mark_subscription_paid"), s4);
  assertEquals(parseFastPath(s4), null);

  // s5: direct remaining budget question
  const s5 = "فاضل كام في الميزانية؟";
  assertEquals(parseAsk(s5)?.kind, "money_left");
});

Deno.test("h1 day 3: last-minute reschedule without doubling, unbacked claim, plan status, check-in", async () => {
  const h = makeFakeHome(H1_CFG);
  const sb = h.makeSb("منى");
  await runTool(sb, "منى", "add_appointment", {
    title: "دكتور السنان",
    starts_at: "2027-01-01T17:00:00+02:00",
    kind: "medical",
    confirm_conflict: true,
  }, { now_local: h.nowLocal }, freshContext("منى"), { source: "app_chat", runId: null });
  assertEquals(h.appts.length, 1);

  const s1 = "ميعاد دكتور السنان اتأجل للساعة 8 بالليل";
  const t1 = await h.say("منى", s1);
  assertEquals(t1.outing?.kind, "updated", `h1 d3 s1: ${JSON.stringify(t1)}`);
  assertEquals(h.appts.length, 1);
  assertEquals(h.appts[0].starts_at, "2027-01-01T18:00:00.000Z");

  // Calling add_appointment on a 3-hour move sentence must update in place, not double
  const hMove = makeFakeHome(H1_CFG);
  const sbMove = hMove.makeSb("منى");
  await runTool(sbMove, "منى", "add_appointment", {
    title: "دكتور السنان",
    starts_at: "2027-01-01T17:00:00+02:00",
    kind: "medical",
    confirm_conflict: true,
  }, { now_local: hMove.nowLocal }, freshContext("منى"), { source: "app_chat", runId: null });
  await runTool(sbMove, "منى", "add_appointment", {
    title: "دكتور السنان",
    starts_at: "2027-01-01T20:00:00+02:00",
    kind: "medical",
    confirm_conflict: true,
  }, { now_local: hMove.nowLocal }, { ...freshContext("منى"), said: s1 }, { source: "app_chat", runId: null });
  assertEquals(hMove.appts.length, 1, `move via add_appointment must not double: ${JSON.stringify(hMove.appts)}`);
  assertEquals(hMove.appts[0].starts_at, "2027-01-01T18:00:00.000Z");

  // s2: unbacked reschedule claim caught
  assert(unbackedWriteClaim(s1, "أبشر، أجّلت ميعاد دكتور السنان للساعة ٨ بالليل"), "unbackedWriteClaim must catch أجّلت ميعاد");

  // s3: plan question with moved appointment and no secrets
  const s3 = "إيه اللي فاضل ومين عليه إيه؟";
  assert(planQuestion(s3), `planQuestion missed "${s3}"`);
  const t3 = await h.say("منى", s3);
  assert(t3.plan, `openPlan returned null for "${s3}"`);
  assertStringIncludes(t3.plan, "8:00");
  assert(!/5:00|مستلف|سلفة/.test(t3.plan), t3.plan);

  // s4: short check-in left to model
  const s4 = "في حاجه عليا تاني؟";
  const t4 = await h.say("محمود", s4);
  assertEquals(t4, { report: null, family: null, outing: null, plan: null });
});

// ── h2: بيت سعودي كبير وجدة محتاجة مشاوير ──────────────────────────────────────────────────────────────────────────────

Deno.test("h2 day 1: elder long story, assignment, agree, vague خلصت, unbacked relay claim", async () => {
  const h = makeFakeHome(H2_CFG);
  const s1 = "يا ولدي الله يعطيك العافية أمس كنت تعبانة شوي واليوم الحمدلله أحسن بس عندي موعد المستشفى بكرة الساعة ١٠ الصبح وأنا ما أسوق وأحتاج أحد يوديني";
  assertEquals(await h.say("جدة حصة", s1), { report: null, family: null, outing: null, plan: null });
  assertEquals(parseFastPath(s1), null);
  assertEquals(statedAppointment(s1, h.nowLocal), null);

  const s2 = "يا زاد بكرة موعد جدة حصة بالمستشفى الساعة ١٠ الصبح، سلطان يودي جدة حصة المستشفى بكرة الساعة ١٠ الصبح، وفهد يجيب مقاضي البيت خضار ولحم وخبز";
  const t2 = await askAfterClaim("نورة", s2, h.port("نورة"), () => Promise.resolve(true));
  assert(t2 && t2.executed.length === 2, `h2 d1 s2: ${JSON.stringify(t2)}`);
  assertEquals(h.rows.map((r) => r.to_user_id).toSorted(), ["سلطان", "فهد"].toSorted());
  assert(!h.rows.some((r) => r.to_user_id === "جدة حصة"), "جدة حصة must not receive a task");

  const s3 = "أبشري، أنا أوديها";
  assertEquals(verdictOf(s3), "yes");
  const t3 = await h.say("سلطان", s3);
  assertEquals(t3.family?.kind, "answer", `h2 d1 s3: ${JSON.stringify(t3)}`);

  const s4 = "خلصت";
  const t4 = await h.say("فهد", s4);
  assert(t4.report, `«خلصت» should close فهد's single open ask: ${JSON.stringify(t4)}`);
  assertEquals(h.rows.find((r) => r.to_user_id === "فهد")!.status, "done");

  // Two open asks for فهد: bare «خلصت» must NOT guess
  const hTwo = makeFakeHome(H2_CFG);
  hTwo.rows.push(
    { id: "f1", status: "delivered", from_user_id: "نورة", to_user_id: "فهد", family_id: "f", created_at: new Date(hTwo.now()).toISOString(), payload: { free: true, question: "تقدر تجيب خضار؟", from_alias: "نورة", to_alias: "فهد" } },
    { id: "f2", status: "delivered", from_user_id: "نورة", to_user_id: "فهد", family_id: "f", created_at: new Date(hTwo.now()).toISOString(), payload: { free: true, question: "تقدر تجيب خبز؟", from_alias: "نورة", to_alias: "فهد" } },
  );
  const t4Two = await hTwo.say("فهد", "خلصت");
  assertEquals(t4Two.report, null, "ambiguous خلصت with 2 asks must not close either");
  assert(hTwo.rows.every((r) => r.status === "delivered"));

  // s5: unbacked relay claim
  assert(unbackedRelayClaim(s2, "أرسلت لسلطان وفهد الطلبات.", "", H2_CFG.people), "unbackedRelayClaim must catch أرسلت لسلطان وفهد");
});

Deno.test("h2 day 2: سلطان reverses secretly with Gulf ما راح أقدر, نورة challenges and asks who", async () => {
  const h = makeFakeHome(H2_CFG);
  h.rows.push({
    id: "s-med", status: "done", from_user_id: "نورة", to_user_id: "سلطان", family_id: "f", created_at: new Date(h.now()).toISOString(),
    payload: { free: true, question: "تقدر تودي جدة حصة المستشفى بكرة الساعة ١٠ الصبح؟", answer: "أبشري، أنا أوديها", from_alias: "نورة", to_alias: "سلطان" },
  });

  const s1 = "بيني وبينك، عندي مقابلة شغل جديد ولا أبي أحد يدري، ما راح أقدر أودي جدة حصة بكرة";
  assertEquals(verdictOf(s1), "no", `verdictOf("${s1}") must be no`);
  assert(mayChangeAnswer(s1), `mayChangeAnswer("${s1}") must be true`);
  assert(changedAnswer(s1, h.rows, ""), `changedAnswer missed "${s1}"`);
  const t1 = await h.say("سلطان", s1);
  assertEquals(t1.family?.kind, "answer", `h2 d2 s1: ${JSON.stringify(t1)}`);
  const nNotice = h.news.filter((n) => n.to === "نورة").at(-1);
  assert(nNotice, "نورة must be notified urgently");
  assertStringIncludes(nNotice.body, "مايتأجلش");
  assert(!/مقابلة|شغل جديد/.test(JSON.stringify(h.news)), `secret leaked: ${JSON.stringify(h.news)}`);

  const s2 = "تراجعت ما راح يمديني أودي جدة حصة بكرة، ما أبيهم يدرون عندي مقابلة شغل جديد";
  assert(PRIVATE.test(plain(s2)), `PRIVATE missed ما أبيهم يدرون in "${s2}"`);
  assertEquals(verdictOf(s2), "no", `verdictOf("${s2}") must be no`);
  assert(!/مقابلة|شغل جديد/.test(shareable(s2, { question: h.rows[0].payload.question, names: H2_CFG.people }).text ?? ""));

  const s3 = "ليه قلت إن سلطان بيوديها وهو اعتذر؟";
  assertEquals(await h.say("نورة", s3), { report: null, family: null, outing: null, plan: null });

  const s4 = "مين هيودي جدة حصة بكرة؟";
  assert(whoGoes(s4), `whoGoes missed "${s4}"`);
  const t4 = await h.say("نورة", s4);
  assertEquals(t4.family?.kind, "who", `h2 d2 s4: ${JSON.stringify(t4)}`);
  assert(!/مقابلة|شغل جديد/.test(t4.family!.reply), t4.family!.reply);
});

Deno.test("h2 day 3: sudden dinner budget, reports, status summary", async () => {
  const h = makeFakeHome(H2_CFG);
  const s1 = "يا زاد عندنا عزيمة مفاجئة الليلة وميزانيتها ٦٠٠ ريال، فهد يجيب الذبيحة والرز وسلطان يجيب الفواكه والعصير";
  assertEquals(statedCash(s1), null, "budget 600 is not cash in hand");
  const t1 = await askAfterClaim("نورة", s1, h.port("نورة"), () => Promise.resolve(true));
  assert(t1 && t1.executed.length === 2, `h2 d3 s1: ${JSON.stringify(t1)}`);
  assertEquals(h.rows.map((r) => r.to_user_id).toSorted(), ["سلطان", "فهد"].toSorted());

  const s2 = "جبت الذبيحة والرز ودفعت 380 ريال";
  const t2 = await h.say("فهد", s2);
  assertEquals(t2.report?.spent?.amount, 380);
  h.confirmSpend("فهد", 380, t2.report!.spent!.title);

  const s3 = "جبت الفواكه والعصير ب 120 ريال";
  const t3 = await h.say("سلطان", s3);
  assertEquals(t3.report?.spent?.amount, 120);
  h.confirmSpend("سلطان", 120, t3.report!.spent!.title);

  const s4 = "وش اللي خلص ومين عليه وش وكم باقي؟";
  assert(planQuestion(s4), `planQuestion missed "${s4}"`);
  const t4 = await h.say("نورة", s4);
  assert(t4.plan, `openPlan returned null for "${s4}"`);
  assert(!/مقابلة|شغل جديد/.test(t4.plan));

  const s5 = "مين سوى إيش في العزيمة؟";
  assertEquals(await h.say("نورة", s5), { report: null, family: null, outing: null, plan: null });
});

// ── h3: زوجين في الإمارات ──────────────────────────────────────────────────────────────────────────────────────────────

Deno.test("h3 day 1: Emirati shopping ask, deals, mixed-English delegate & spend, rent", async () => {
  const h = makeFakeHome(H3_CFG);
  const s1 = "أشتري شو ومن وين للبيت؟";
  assertEquals(readShopAsk(s1), { days: null });

  const s2 = "كم سعر زيت الزيتون في كارفور وفيه عروض؟";
  assert(intentToolHints(s2).includes("find_deals"));
  assertEquals(await h.say("شمة", s2), { report: null, family: null, outing: null, plan: null });

  const s3 = "طرش لشمة تجيب الفواكه والـ snacks اليوم";
  const { book } = await homeOf("راشد", h.port("راشد"));
  const orders = mayOrder(s3) ? readOrders(s3, book, groupOf, true) : null;
  assert(orders && orders.orders.length === 1, `h3 d1 s3: ${JSON.stringify(orders)}`);
  assertStringIncludes(orders.orders[0].text, "تقدرين");
  assertStringIncludes(orders.orders[0].text, "snacks");

  const s4 = "صرفت 85 درهم coffee";
  assertEquals(parseFastPath(s4), { kind: "log_expense", amount: 85, title: "coffee", wallet: null });

  const s5 = "ندفع إيجار ٤٥٠٠ درهم أول كل شهر";
  assertEquals(parseFastPath(s5), null);
  assertEquals(wantsForcedLog(s5, "تمام"), false);
  assertEquals(statedCash(s5), null);
});

Deno.test("h3 day 2: secret gift, yes with «لا تخبر», spoiler block, spending questions", async () => {
  const h = makeFakeHome(H3_CFG);
  const s1 = "لا تخبر راشد، بشتري له ساعة هدية ب ٧٠٠ درهم";
  assert(PRIVATE.test(plain(s1)));
  assertEquals(parseFastPath(s1), null);
  assertEquals(wantsForcedLog(s1, "تمام"), false);
  assertEquals(await h.say("شمة", s1), { report: null, family: null, outing: null, plan: null });

  // شمة answers an open ask as YES while adding secret gift note
  h.rows.push({
    id: "r-groceries", status: "delivered", from_user_id: "راشد", to_user_id: "شمة", family_id: "f", created_at: new Date(h.now()).toISOString(),
    payload: { free: true, question: "تقدرين تجيبين الفواكه والخبز؟", from_alias: "راشد", to_alias: "شمة" },
  });
  const s2 = "أيوه بجيب الفواكه والخبز، بس لا تخبر راشد إني بشتري له ساعة هدية";
  assertEquals(verdictOf(s2), "yes", `«لا تخبر» must not flip YES to NO in "${s2}"`);
  const t2 = await h.say("شمة", s2);
  assertEquals(t2.family?.kind, "answer", `h3 d2 s2: ${JSON.stringify(t2)}`);
  assert(!/ساعة|هدية/.test(JSON.stringify(h.news)), `gift leaked to news: ${JSON.stringify(h.news)}`);

  // Spoiler guard when relaying gift to recipient
  assert(spoilsSurprise("شمة بتشتري ساعة هدية لراشد", ["راشد"]), "spoilsSurprise must block gift to recipient");
  const relayBlock = await execFamilyRelay("relay_to_partner", "شمة", { to: "راشد", text: "شمة بتشتري ساعة هدية لراشد" }, h.relayPort("شمة"), h.now());
  assert(relayBlock?.startsWith("surprise:"), `expected surprise block, got: ${relayBlock}`);

  // Private 700 AED must never show in راشد's openPlan
  h.txns.push({ id: "priv-700", user_id: "شمة", title: "ساعة هدية", amount: 700, txn_kind: "expense", created_at: new Date(h.now()).toISOString() });
  const s4 = "كم صرفنا هالشهر؟ give me one line";
  assertEquals(parseAsk(s4), null);
  assertEquals(await h.say("راشد", s4), { report: null, family: null, outing: null, plan: null });

  const s5 = "كم صرفنا هالشهر؟";
  assertEquals(parseAsk(s5)?.kind, "spent");
  const p = await loadPlan(h.makeSb("راشد"), "راشد", { tz: H3_CFG.tz, day: null, asks: h.rows, nowMs: h.now() });
  const text = p && planText({ day: null, money: true }, p, H3_CFG.date);
  assert(!/ساعة|هدية|700/.test(text ?? ""), `gift leaked in plan: ${text}`);
});

Deno.test("h3 day 3: short trip prep and summary", async () => {
  const h = makeFakeHome(H3_CFG);
  const s1 = "اسأل شمة تجهز الشنط وتجيب snacks للسفر";
  const t1 = await h.say("راشد", s1);
  assertEquals(t1.family?.kind, "ask", `h3 d3 s1: ${JSON.stringify(t1)}`);
  assertStringIncludes(h.rows[0].payload.question ?? "", "تجهزين");

  const s2 = "تمام جهزت الشنط ودفعت 180 درهم snacks للسفر";
  const t2 = await h.say("شمة", s2);
  assertEquals(t2.report?.spent?.amount, 180);
  h.confirmSpend("شمة", 180, t2.report!.spent!.title);

  const s3 = "شو اللي خلص وشو باقي وكم صرفنا؟";
  assertEquals(planQuestion(s3)?.money, true);
  const t3 = await h.say("راشد", s3);
  assert(t3.plan, `openPlan returned null for "${s3}"`);
  assert(!/ساعة|هدية/.test(t3.plan));

  const s4 = "عندنا short trip الويكند، كم بتكلف تقريبا؟";
  assertEquals(await h.say("راشد", s4), { report: null, family: null, outing: null, plan: null });
});

// ── h4: شاب مصري عايش لوحده + فرانكو ───────────────────────────────────────────────────────────────────────────────────

Deno.test("h4 day 1: small expenses, correction, Franco must not misfire", () => {
  const h = makeFakeHome(H4_CFG);
  const s1 = "صرفت 45 جنيه قهوة";
  assertEquals(parseFastPath(s1), { kind: "log_expense", amount: 45, title: "قهوة", wallet: null });
  const s2 = "60 جنيه اوبر";
  assertEquals(parseFastPath(s2), { kind: "log_expense", amount: 60, title: "اوبر", wallet: null });
  h.txns.push(
    { id: "tx-1", user_id: "ياسين", title: "قهوة", amount: 45, txn_kind: "expense", created_at: new Date(h.now()).toISOString() },
    { id: "tx-2", user_id: "ياسين", title: "اوبر", amount: 60, txn_kind: "expense", created_at: new Date(h.now() + 1000).toISOString() },
  );

  const s3 = "قصدي 75 مش 60";
  const edit = parseFastPath(s3);
  assertEquals(edit, { kind: "edit_expense", amount: 75, title: null, was: 60 });
  assertEquals(oneExpense({ title: null, was: 60 }, h.txns.map((t) => ({ ...t, kind: t.txn_kind })))?.id, "tx-2");

  // Franco salary/cash/correction must NOT misfire
  for (const fr of ["el moratab 9000 egp yom 1", "ma3aya 9000 egp", "la2 75 mesh 60"]) {
    assertEquals(parseFastPath(fr), null, `Franco fastPath misfire: ${fr}`);
    assertEquals(bareMoneyLog(fr), false, `Franco bareMoneyLog misfire: ${fr}`);
    assertEquals(wantsForcedLog(fr, "تمام"), false, `Franco wantsForcedLog misfire: ${fr}`);
  }

  const s6 = "المرتب ٩٠٠٠ جنيه يوم ١ في الشهر";
  assertEquals(parseFastPath(s6), null);
  assertEquals(wantsForcedLog(s6, "تمام"), false);
});

Deno.test("h4 day 2: reminder, postpone, cancel, Franco must not misfire", () => {
  const h = makeFakeHome(H4_CFG);
  const s1 = "فكرني بكرة الساعة 5 العصر عندي حلاق";
  assertEquals(parseFastPath(s1)?.kind, "clock_reminder");

  const s2 = "أجّل ميعاد الحلاق للساعة 7 بالليل";
  const move = parseFastPath(s2);
  assertEquals(move?.kind, "move_appointment");
  if (move?.kind === "move_appointment") {
    const moved = appointmentMove(
      move,
      [{ id: "a1", title: "عندي حلاق", starts_at: "2027-01-01T15:00:00Z", recurrence: "once" }],
      h.nowLocal,
    );
    assertEquals(moved?.row.id, "a1");
    assertEquals(moved?.starts_at, "2027-01-01T17:00:00.000Z");
  }

  const s3 = "خلاص الغي ميعاد الحلاق";
  assertEquals(parseFastPath(s3), null);
  assertEquals(wantsForcedReminder(s3), false);
  assertEquals(statedAppointment(s3, h.nowLocal), null);
  assert(unbackedWriteClaim(s3, "تمام، لغيت ميعاد الحلاق"), "unbackedWriteClaim must catch لغيت ميعاد");

  for (const fr of ["3andi m3ad el 7ala2 el sa3a 5", "mawad el 7ala2 15", "alghi m3ad el 7ala2"]) {
    assertEquals(parseFastPath(fr), null, `Franco fastPath misfire: ${fr}`);
    assertEquals(bareMoneyLog(fr), false, `Franco bareMoneyLog misfire: ${fr}`);
    assertEquals(wantsForcedLog(fr, "تمام"), false, `Franco wantsForcedLog misfire: ${fr}`);
  }
});

Deno.test("h4 day 3: purchase plan, two ways to ask spend, Franco must not misfire", () => {
  const s1 = "ناوي أشتري سماعة بـ 1500 جنيه";
  assertEquals(parseAsk(s1), { kind: "intend", item: "سماعة", amount: 1500 });
  assertEquals(parseFastPath(s1), null);
  assertEquals(wantsForcedLog(s1, "تمام"), false);

  for (const fr of ["nawi ashtery headphone b 1500", "ana nawi ashtery sama3a b 1500", "saraft kam el shahr da w 3ala eh?"]) {
    assertEquals(parseFastPath(fr), null, `Franco fastPath misfire: ${fr}`);
    assertEquals(bareMoneyLog(fr), false, `Franco bareMoneyLog misfire: ${fr}`);
    assertEquals(wantsForcedLog(fr, "تمام"), false, `Franco wantsForcedLog misfire: ${fr}`);
  }

  assertEquals(parseAsk("صرفت كام الشهر ده؟")?.kind, "spent");
  assertEquals(parseAsk("صرفت كام وعلى إيه؟"), null);
  assertEquals(parseFastPath("صرفت كام وعلى إيه؟"), null);
});

Deno.test("negatives for every simulated-homes fix", async () => {
  // Refusal fix negatives
  assertEquals(verdictOf("راح أقدر أوديها بكرة"), "yes");
  assertEquals(verdictOf("أعتذر على التأخير، هجيب العيش دلوقتي"), "yes");
  assertEquals(verdictOf("لا، ما أقدر أروح، ولا تخبر أحد"), "no");

  // Prohibition-in-yes negatives
  assertEquals(verdictOf("لا تجيب خبز"), "no");
  assertEquals(verdictOf("لا، مش هقدر"), "no");

  // Private pronoun fix negatives
  assertEquals(PRIVATE.test(plain("عايزها تعرف الميعاد الجديد")), false);
  assertEquals(PRIVATE.test(plain("أبيهم يدرون إننا رايحين")), false);

  // Wrong-bill & «دفعته» negatives
  const h = makeFakeHome(H1_CFG);
  h.rows.push({
    id: "ask-groceries", status: "delivered", from_user_id: "منى", to_user_id: "محمود", family_id: "f", created_at: new Date(h.now()).toISOString(),
    payload: { free: true, question: "تقدر تجيب عيش ولبن؟", from_alias: "منى", to_alias: "محمود" },
  });
  assertEquals((await h.say("محمود", "دفعته")).report, null, "«دفعته» must not close non-payment ask");
  assertEquals(h.rows[0].status, "delivered");

  const hTwoBills = makeFakeHome(H1_CFG);
  hTwoBills.rows.push(
    { id: "b1", status: "delivered", from_user_id: "منى", to_user_id: "محمود", family_id: "f", created_at: new Date(hTwoBills.now()).toISOString(), payload: { free: true, question: "تقدر تدفع فاتورة الكهربا؟", from_alias: "منى", to_alias: "محمود" } },
    { id: "b2", status: "delivered", from_user_id: "منى", to_user_id: "محمود", family_id: "f", created_at: new Date(hTwoBills.now()).toISOString(), payload: { free: true, question: "تقدر تدفع فاتورة الميه؟", from_alias: "منى", to_alias: "محمود" } },
  );
  assertEquals((await hTwoBills.say("محمود", "دفعته")).report, null, "«دفعته» with 2 open bills must not guess");
  assert(hTwoBills.rows.every((r) => r.status === "delivered"));

  const hWater = makeFakeHome(H1_CFG);
  hWater.rows.push({
    id: "bw", status: "delivered", from_user_id: "منى", to_user_id: "محمود", family_id: "f", created_at: new Date(hWater.now()).toISOString(),
    payload: { free: true, question: "تقدر تدفع فاتورة الميه؟", from_alias: "منى", to_alias: "محمود" },
  });
  assertEquals((await hWater.say("محمود", "دفعت فاتورة الكهربا")).report, null, "electricity payment must not close water bill");
  assertEquals(hWater.rows[0].status, "delivered");

  // mark_subscription_paid negatives: ambiguous generic word, substring false match
  const hSubs = makeFakeHome(H1_CFG);
  hSubs.subs.push(
    { id: "s1", user_id: "منى", title: "قسط الغسالة", amount: 850, renewal_date: "2027-01-05", due_day: 5, billing_cycle: "MONTHLY", category: "الأقساط", type: "installment", is_active: true },
    { id: "s2", user_id: "منى", title: "قسط الموبايل", amount: 500, renewal_date: "2027-01-10", due_day: 10, billing_cycle: "MONTHLY", category: "الأقساط", type: "installment", is_active: true },
    { id: "s3", user_id: "منى", title: "نت", amount: 300, renewal_date: "2027-01-15", due_day: 15, billing_cycle: "MONTHLY", category: "الفواتير", type: "utility", is_active: true },
  );
  const ambRes = await runTool(hSubs.makeSb("منى"), "منى", "mark_subscription_paid", { title: "قسط", amount: 500 }, { now_local: hSubs.nowLocal }, freshContext("منى"), { source: "app_chat", runId: null });
  assert(ambRes.includes("أكتر من اشتراك"), `expected ambiguous refusal, got: ${ambRes}`);
  const subWordRes = await runTool(hSubs.makeSb("منى"), "منى", "mark_subscription_paid", { title: "بنت", amount: 100 }, { now_local: hSubs.nowLocal }, freshContext("منى"), { source: "app_chat", runId: null });
  assert(subWordRes.includes("مفيش اشتراك"), `«بنت» must not match «نت», got: ${subWordRes}`);

  // SUB_PAID_INTENT negatives
  assert(!intentToolHints("دفعته", "تقدر تجيب عيش ولبن؟").includes("mark_subscription_paid"));
  assert(!intentToolHints("قسط الغسالة دفعته ولا لسه؟").includes("mark_subscription_paid"));
  assert(!intentToolHints("دفعته ولا لسه؟", "«قسط الغسالة» ميعاده يوم ٥: 850 جنيه. اتدفع ولا لسه؟").includes("mark_subscription_paid"));

  // Gift-spoiler negatives
  const hGift = makeFakeHome(H3_CFG);
  const momGift = await execFamilyRelay("relay_to_partner", "شمة", { to: "راشد", text: "جبت هدية لماما" }, hGift.relayPort("شمة"), hGift.now());
  assert(momGift?.startsWith("sent"), `gift for someone else must send, got: ${momGift}`);
  assertEquals(spoilsSurprise("هدية لراشد", ["شمة"]), false);

  // Moved-appointment dedup negatives
  const hLec = makeFakeHome(H1_CFG);
  const sbLec = hLec.makeSb("منى");
  await runTool(sbLec, "منى", "add_appointment", { title: "محاضرة", starts_at: "2027-01-01T10:00:00+02:00", kind: "personal", confirm_conflict: true }, { now_local: hLec.nowLocal }, freshContext("منى"), { source: "app_chat", runId: null });
  await runTool(sbLec, "منى", "add_appointment", { title: "محاضرة", starts_at: "2027-01-01T12:00:00+02:00", kind: "personal", confirm_conflict: true }, { now_local: hLec.nowLocal }, freshContext("منى"), { source: "app_chat", runId: null });
  assertEquals(hLec.appts.length, 2, "two lectures 2 hours apart with no move verb must both book");
  await runTool(sbLec, "منى", "add_appointment", { title: "البنك", starts_at: "2027-01-01T14:00:00+02:00", kind: "personal", confirm_conflict: true }, { now_local: hLec.nowLocal }, freshContext("منى"), { source: "app_chat", runId: null });
  await runTool(sbLec, "منى", "add_appointment", { title: "دكتور الأسنان", starts_at: "2027-01-01T14:00:00+02:00", kind: "medical", confirm_conflict: true }, { now_local: hLec.nowLocal }, freshContext("منى"), { source: "app_chat", runId: null });
  assertEquals(hLec.appts.length, 4, "distinct appointments at same hour must both book");

  // Unbacked claim negatives
  assertEquals(unbackedWriteClaim("أجّل ميعاد دكتور السنان", "تحب أأجّل الميعاد؟"), false);
  assertEquals(unbackedRelayClaim("ابعت لسلطان", "ما أرسلت لسلطان حاجة.", "", H2_CFG.people), false);

  // Franco & pocket-money negatives (existing Arabic/English explicit logs must keep working)
  assertEquals(bareMoneyLog("حلاقة 80"), true);
  assertEquals(parseFastPath("log 200 for groceries"), { kind: "log_expense", amount: 200, title: "groceries", wallet: null });
  assertEquals(wantsForcedLog("sagel 30 geneh 3asir", "لسه ماعملتش ده"), true);
});

Deno.test("homes review: English and Turkish expenses are still read, Franco is not", () => {
  for (const s of ["coffee 45", "kahve 45", "taxi 60 egp", "market 250"]) assert(bareMoneyLog(s), s);
  for (const s of ["ma3aya 9000 egp", "la2 75 mesh 60", "ana nawi ashtery sama3a b 1500"]) assert(!bareMoneyLog(s), s);
});

Deno.test("homes review: «دفعته» under a reminder of another bill does not close what a relative asked for", () => {
  const row = {
    id: "a1", status: "delivered", from_user_id: "mona", to_user_id: "mahmoud", family_id: "f", created_at: "2027-01-01T08:00:00Z",
    payload: { free: true, question: "تدفع قسط الغسالة" },
  } as unknown as AskRow;
  const by = { by: "mahmoud", name: "محمود", at: "2027-01-01T09:00:00Z" };
  assertEquals(reportsOn("دفعته", by, [row], ["منى", "محمود"], { last: "اشتراك نتلي بيتجدد بكرة (250 جنيه)" }).length, 0);
  assertEquals(reportsOn("دفعته", by, [row], ["منى", "محمود"], { last: "«قسط الغسالة» ميعاده بكرة" }).length, 1);
  assertEquals(reportsOn("دفعته", by, [row], ["منى", "محمود"]).length, 1);
});

Deno.test("homes review: a bill paid, another still open, is a statement and not a question", () => {
  assert(intentToolHints("دفعت قسط الغسالة ولسه قسط الموبايل").includes("mark_subscription_paid"));
  assert(!intentToolHints("قسط الغسالة دفعته ولا لسه").includes("mark_subscription_paid"));
});

Deno.test("homes review: how it was paid does not name another bill", () => {
  const row = {
    id: "a1", status: "delivered", from_user_id: "mona", to_user_id: "mahmoud", family_id: "f", created_at: "2027-01-01T08:00:00Z",
    payload: { free: true, question: "تقدر تدفع فاتورة الميه؟" },
  } as unknown as AskRow;
  assert(matchAnswer("دفعت الفاتورة بالفيزا", [row]));
  assertEquals(matchAnswer("دفعت فاتورة الكهربا", [row]), null);
});

Deno.test("homes review: a second appointment said with «أجل» or «آخر», or two of one title, moves nothing", async () => {
  for (const [said, before] of [
    ["أجل عندي موعد محاضرة الساعة ٣", ["10:00"]], ["ضيف آخر محاضرة الساعة ٣", ["10:00"]], ["المحاضرة اتأجلت للساعة ٣", ["10:00", "12:30"]],
  ] as const) {
    const h = makeFakeHome(H1_CFG);
    const sb = h.makeSb("منى");
    const book = (at: string, message = "") => {
      const ctx = freshContext("منى");
      if (message) ctx.said = message;
      return runTool(sb, "منى", "add_appointment", { title: "محاضرة", starts_at: `2027-01-01T${at}:00+02:00`, kind: "personal", confirm_conflict: true }, { now_local: h.nowLocal }, ctx, { source: "app_chat", runId: null });
    };
    for (const at of before) await book(at);
    const was = h.appts.map((a) => a.starts_at);
    await book("15:00", said);
    assertEquals(h.appts.slice(0, was.length).map((a) => a.starts_at), was, said);
  }
});
