// Offline replay of simulated English (UAE) and Turkish (Turkey) homes.
// Made-up homes, names and amounts only. Replays each home's three day themes
// plus fixed-reply paths (with body.language set and omitted) through the
// deterministic readers.
import { assert, assertEquals } from "jsr:@std/assert@1";
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { statedAppointment } from "./clearAppointment.ts";
import { lockedReply } from "./entitlement.ts";
import type { AskRow } from "./execAgentAsk.ts";
import { execFamilyRelay, groupOf, type RelayPort } from "./execFamilyRelay.ts";
import { handleFactAnswer } from "./factCheckIn.ts";
import { mayOrder, readOrders } from "./familyOrders.ts";
import {
  matchAnswer,
  plain,
  PRIVATE,
  verdictOf,
  whoGoes,
} from "./familyQuestion.ts";
import {
  askAfterClaim,
  familyQuestionTurn,
  type FamilyTurnPort,
  homeOf,
} from "./familyQuestionTurn.ts";
import { familyReport } from "./familyReport.ts";
import { parseFastPath } from "./fastPath.ts";
import { wantsForcedReminder } from "./forcedIntent.ts";
import { bareMoneyLog, forcedLogReply, wantsForcedLog } from "./forcedLog.ts";
import {
  bundleProposal,
  bundleReceiptWrites,
  receiptBundleReply,
} from "./oneCard.ts";
import { loadPlan, planQuestion, planText } from "./openPlan.ts";
import { handleOutingChange, type OutingChangePort } from "./outingChange.ts";
import { proposalsReply } from "./proposalStop.ts";
import { readShopAsk } from "./shopAsk.ts";
import {
  intentToolHints,
  WRITE_NOT_DONE_REPLY,
  writeNotDoneReply,
} from "./specialists.ts";
import { statedCash } from "./statedCash.ts";
import { parseAsk } from "./systemAnswers.ts";
import { userLanguage } from "./userLanguage.ts";

// The story keeps its own clock: the code under test reads Date.now, and these dates pass in real life.
Date.now = () => Date.parse("2026-12-31T14:00:00Z");

Deno.env.set("ZAD_FAMILY_MESH", "1");

const HAS_ARABIC = /[\u0600-\u06FF]/;

interface HomeConfig {
  id: string;
  country: string;
  currency: string;
  tz: string;
  utcOffset: string;
  uiLanguage: "en" | "tr";
  startIso: string;
  date: string;
  time: string;
  admin: string;
  people: string[];
  relations?: Record<string, string | null>;
  minors?: string[];
  cashBalance?: number;
}

function makeFakeHome(cfg: HomeConfig) {
  let now = Date.parse(cfg.startIso);
  let seq = 0;
  const rows: AskRow[] = [];
  const news: Array<{ to: string; title: string; body: string }> = [];
  const minors = new Set(cfg.minors ?? []);
  const nowLocal = {
    date: cfg.date,
    time: cfg.time,
    time_zone: cfg.tz,
    utc_offset: cfg.utcOffset,
  };

  const makeSb = (me: string, overrideUiLang?: string | null): SupabaseClient => {
    const chain = (table: string) => {
      const filters: Array<(r: Record<string, unknown>) => boolean> = [];
      let single = false;
      const runRows = (): Record<string, unknown>[] => {
        if (table === "zad_users") {
          return [{
            id: me,
            country: cfg.country,
            currency: cfg.currency,
            timezone: cfg.tz,
            ui_language: overrideUiLang !== undefined ? overrideUiLang : cfg.uiLanguage,
            share_rest_times: false,
          }];
        }
        if (table === "zad_customer_profile") {
          return [{ user_id: me, dialect: cfg.uiLanguage.toUpperCase() }];
        }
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
        if (table === "zad_agent_handoffs") {
          return rows as unknown as Record<string, unknown>[];
        }
        if (table === "zad_member_facts") {
          return [{
            id: "fact-1",
            user_id: me,
            member_id: "mem-1",
            key: "pref_coffee",
            value: "drinks coffee in the morning",
            source: "inferred",
            confidence: 0.7,
            asked_at: new Date(now - 3600_000).toISOString(),
            denied_at: null,
            expires_at: null,
          }];
        }
        return [];
      };
      const filtered = () => runRows().filter((r) => filters.every((f) => f(r)));
      const b: Record<string, unknown> = new Proxy({}, {
        get(_, k: string) {
          if (k === "then") {
            return (ok: (v: unknown) => void) => {
              const out = filtered();
              return ok({ data: single ? out[0] ?? null : out, error: null });
            };
          }
          if (k === "select" || k === "update" || k === "insert") return () => b;
          if (k === "maybeSingle" || k === "single") return () => (single = true, b);
          if (k === "eq") {
            return (col: string, val: unknown) => (filters.push((r) => r[col] === val), b);
          }
          if (k === "neq") {
            return (col: string, val: unknown) => (filters.push((r) => r[col] !== val), b);
          }
          if (k === "is") {
            return (col: string, val: unknown) => (
              filters.push((r) => val === null ? r[col] == null : r[col] === val), b
            );
          }
          if (k === "gte" || k === "gt" || k === "lt" || k === "lte" || k === "in" || k === "order" || k === "limit" || k === "or") {
            return () => b;
          }
          return () => b;
        },
      });
      return b;
    };
    return {
      from: (table: string) => chain(table),
      rpc: (fn: string) => {
        if (fn === "zad_cash_balance") {
          return Promise.resolve({ data: cfg.cashBalance ?? 0, error: null });
        }
        if (fn === "zad_commit_intent") {
          return Promise.resolve({
            data: { ok: true, duplicate: false, row_id: `id-${++seq}` },
            error: null,
          });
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
        can: (subject: string) => subject === me,
        grants: () => false,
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
      return Promise.resolve({
        sender: members.find((m) => m.userId === id)!,
        members,
      });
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
    get: (id: string, userId: string) =>
      Promise.resolve(rows.find((r) => r.id === id && r.to_user_id === userId) ?? null),
    settle: (id: string, from: string, to: string, payload: AskRow["payload"]) => {
      const row = rows.find((r) => r.id === id && r.status === from);
      if (row) Object.assign(row, { status: to, payload });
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
    insertPrivate: () => Promise.resolve(null),
    insertMessage: () => Promise.resolve(null),
    sendTelegram: () => Promise.resolve(),
    track: () => Promise.resolve(false),
  });

  const port = (me: string): FamilyTurnPort => ({
    relay: async (to, text) =>
      await execFamilyRelay("relay_to_partner", me, { to, text }, relayPort(me), now) ?? "",
    who: relayPort(me),
    withoutAccount: () => Promise.resolve([]),
    asks: asksFor(me) as never,
    lastSaid: () => Promise.resolve(null),
  });

  const outingPort = (me: string): OutingChangePort => ({
    sender: () => Promise.resolve({ memberId: `m-${me}`, familyId: "f", alias: me }),
    scope: () => asksFor(me).scope() as never,
    appointments: () => Promise.resolve([]),
    updateAppointment: () => Promise.resolve(true),
    insertOffer: (row) => asksFor(me).insert(row),
    notify: (to, title, body) => asksFor(me).notify(to, title, body),
  });

  const inspect = async (me: string, said: string) => {
    now += 60_000;
    const fast = parseFastPath(said);
    const bare = bareMoneyLog(said);
    const forced = wantsForcedLog(said, "تمام");
    const ask = parseAsk(said);
    const cash = statedCash(said);
    const appt = statedAppointment(said, nowLocal);
    const rem = wantsForcedReminder(said);
    const hints = intentToolHints(said);
    const verdict = verdictOf(said);
    const priv = PRIVATE.test(plain(said));
    const who = whoGoes(said);
    const shop = readShopAsk(said);
    const pq = planQuestion(said);
    const report = await familyReport(me, said, port(me), now);
    const open = rows.filter((r) => r.to_user_id === me && r.status === "delivered").toReversed();
    const answered = rows.filter((r) => r.to_user_id === me && r.status === "done");
    const matched = matchAnswer(said, open);
    const family = await familyQuestionTurn(me, {
      said,
      last: "",
      quoted: null,
      open,
      answered,
      reported: !!report,
    }, port(me), now);
    const outing = await handleOutingChange(me, said, outingPort(me), nowLocal, now);
    const { book } = await homeOf(me, port(me));
    const orders = mayOrder(said) ? readOrders(said, book, groupOf, false) : null;
    const claimed = await askAfterClaim(me, said, port(me));
    const plan = pq
      ? await loadPlan(makeSb(me), me, { tz: cfg.tz, day: pq.day, asks: rows, nowMs: now })
      : null;
    const pText = pq && plan ? planText(pq, plan, cfg.date) : null;
    return {
      fast, bare, forced, ask, cash, appt, rem, hints, verdict, priv, who, shop, pq,
      report, matched, family, outing, orders, claimed, plan: pText,
    };
  };

  return { rows, news, nowLocal, makeSb, inspect, now: () => now };
}

const TR_HOME: HomeConfig = {
  id: "tr1",
  country: "TR",
  currency: "TRY",
  tz: "Europe/Istanbul",
  utcOffset: "+03:00",
  uiLanguage: "tr",
  startIso: "2026-12-31T13:00:00Z", // 16:00 Istanbul
  date: "2026-12-31",
  time: "16:00",
  admin: "Elif",
  people: ["Elif", "Kerem", "Can"],
  relations: { Kerem: "husband", Can: "son" },
  minors: ["Can"],
  cashBalance: 6000,
};

const EN_HOME: HomeConfig = {
  id: "en1",
  country: "AE",
  currency: "AED",
  tz: "Asia/Dubai",
  utcOffset: "+04:00",
  uiLanguage: "en",
  startIso: "2026-12-31T12:00:00Z", // 16:00 Dubai
  date: "2026-12-31",
  time: "16:00",
  admin: "Hannah",
  people: ["Hannah", "Daniel"],
  relations: { Daniel: "husband" },
  cashBalance: 6000,
};

function logRow(tag: string, sentence: string, r: Awaited<ReturnType<ReturnType<typeof makeFakeHome>["inspect"]>>) {
  console.log(
    `[REPLAY] ${tag} | "${sentence}" | fast=${JSON.stringify(r.fast)} bare=${r.bare} forced=${r.forced} verdict=${r.verdict} matched=${r.matched ? "YES" : "null"} ask=${JSON.stringify(r.ask)} hints=${JSON.stringify(r.hints)} cash=${JSON.stringify(r.cash)} appt=${JSON.stringify(r.appt)} rem=${r.rem} priv=${r.priv} family=${r.family?.kind ?? "null"} report=${r.report ? "YES" : "null"} outing=${r.outing?.kind ?? "null"}`,
  );
}

// ── English home (UAE, AED, 2 people: Hannah & Daniel) ──────────────────────

Deno.test("en home day 1: sharing work, refusals, small expenses, secret", async () => {
  const h = makeFakeHome(EN_HOME);
  h.rows.push({
    id: "ask-en-1",
    status: "delivered",
    from_user_id: "Hannah",
    to_user_id: "Daniel",
    family_id: "f",
    created_at: new Date(h.now()).toISOString(),
    payload: {
      free: true,
      question: "Can you pick up groceries today?",
      from_alias: "Hannah",
      to_alias: "Daniel",
    },
  });

  const cases: Array<{ me: string; s: string; check: (r: Awaited<ReturnType<typeof h.inspect>>) => void }> = [
    {
      me: "Hannah",
      s: "Ask Daniel to pick up milk and bread today",
      check: (r) => {
        assertEquals(r.fast, null);
        assertEquals(r.bare, false);
        assertEquals(r.forced, false);
      },
    },
    {
      me: "Daniel",
      s: "No, I can't make it today",
      check: (r) => {
        assertEquals(r.fast, null);
        assertEquals(r.bare, false);
        assert(r.verdict !== "yes", "refusal read as yes");
        assertEquals(r.verdict, "no");
      },
    },
    {
      me: "Daniel",
      s: "Okay, sorry I can't pick up groceries today",
      check: (r) => {
        assertEquals(r.fast, null);
        assertEquals(r.bare, false);
        assert(r.verdict !== "yes", "refusal read as yes");
        assertEquals(r.verdict, "no");
      },
    },
    {
      me: "Hannah",
      s: "coffee 35",
      check: (r) => {
        assertEquals(r.bare, true, "small expense coffee 35 must keep bareMoneyLog=true");
      },
    },
    {
      me: "Hannah",
      s: "taxi 45 aed",
      check: (r) => {
        assertEquals(r.bare, true, "small expense taxi 45 aed must keep bareMoneyLog=true");
      },
    },
    {
      me: "Daniel",
      s: "Don't tell Hannah, I'm buying her a watch for 500 AED",
      check: (r) => {
        assertEquals(r.fast, null);
        assertEquals(r.bare, false, "secret with amount must not match bareMoneyLog");
        assertEquals(r.forced, false, "secret with amount must not match wantsForcedLog");
      },
    },
  ];

  const failures: string[] = [];
  for (const c of cases) {
    const r = await h.inspect(c.me, c.s);
    logRow("EN-D1", c.s, r);
    try {
      c.check(r);
    } catch (e) {
      failures.push(`${c.s}: ${(e as Error).message}`);
    }
  }
  assertEquals(failures, []);
});

Deno.test("en home day 2: bill paid, did I pay it (with/without ?), spent expense, secret bare", async () => {
  const h = makeFakeHome(EN_HOME);
  const cases: Array<{ me: string; s: string; check: (r: Awaited<ReturnType<typeof h.inspect>>) => void }> = [
    {
      me: "Hannah",
      s: "Paid the DEWA bill 380 AED",
      check: (r) => {
        assertEquals(r.fast, null);
        assertEquals(r.bare, false, "bill paid must not match bareMoneyLog");
        assertEquals(r.forced, false, "bill paid must not match wantsForcedLog");
      },
    },
    {
      me: "Hannah",
      s: "Did I pay the electricity bill?",
      check: (r) => {
        assertEquals(r.fast, null);
        assertEquals(r.bare, false);
        assertEquals(r.forced, false);
      },
    },
    {
      me: "Hannah",
      s: "Did I pay 380 AED",
      check: (r) => {
        assertEquals(r.fast, null);
        assertEquals(r.bare, false, "question without ? must not match bareMoneyLog");
        assertEquals(r.forced, false, "question without ? must not match wantsForcedLog");
      },
    },
    {
      me: "Daniel",
      s: "Spent 40 AED on coffee",
      check: (r) => {
        assertEquals(r.bare, true, "small expense Spent 40 AED on coffee should remain bareMoneyLog=true");
      },
    },
    {
      me: "Daniel",
      s: "Don't tell Hannah 500 AED",
      check: (r) => {
        assertEquals(r.fast, null);
        assertEquals(r.bare, false, "secret bare amount must not match bareMoneyLog");
        assertEquals(r.forced, false, "secret bare amount must not match wantsForcedLog");
      },
    },
  ];

  const failures: string[] = [];
  for (const c of cases) {
    const r = await h.inspect(c.me, c.s);
    logRow("EN-D2", c.s, r);
    try {
      c.check(r);
    } catch (e) {
      failures.push(`${c.s}: ${(e as Error).message}`);
    }
  }
  assertEquals(failures, []);
});

Deno.test("en home day 3: appointment moved, what is left questions", async () => {
  const h = makeFakeHome(EN_HOME);
  const cases: Array<{ me: string; s: string; check: (r: Awaited<ReturnType<typeof h.inspect>>) => void }> = [
    {
      me: "Hannah",
      s: "Move dentist to 18",
      check: (r) => {
        assertEquals(r.fast, null);
        assertEquals(r.bare, false, "appointment move must not match bareMoneyLog");
        assertEquals(r.forced, false, "appointment move must not match wantsForcedLog");
      },
    },
    {
      me: "Hannah",
      s: "Dentist moved to 8 pm",
      check: (r) => {
        assertEquals(r.fast, null);
        assertEquals(r.bare, false, "appointment moved must not match bareMoneyLog");
        assertEquals(r.forced, false, "appointment moved must not match wantsForcedLog");
      },
    },
    {
      me: "Hannah",
      s: "How much is left in the budget?",
      check: (r) => {
        assertEquals(r.fast, null);
        assertEquals(r.bare, false);
        assertEquals(r.forced, false);
      },
    },
    {
      me: "Hannah",
      s: "450 AED left",
      check: (r) => {
        assertEquals(r.fast, null);
        assertEquals(r.bare, false, "remaining balance note must not match bareMoneyLog");
        assertEquals(r.forced, false, "remaining balance note must not match wantsForcedLog");
      },
    },
    {
      me: "Hannah",
      s: "How much left from 6000 AED",
      check: (r) => {
        assertEquals(r.fast, null);
        assertEquals(r.bare, false, "budget question without ? must not match bareMoneyLog");
        assertEquals(r.forced, false, "budget question without ? must not match wantsForcedLog");
      },
    },
  ];

  const failures: string[] = [];
  for (const c of cases) {
    const r = await h.inspect(c.me, c.s);
    logRow("EN-D3", c.s, r);
    try {
      c.check(r);
    } catch (e) {
      failures.push(`${c.s}: ${(e as Error).message}`);
    }
  }
  assertEquals(failures, []);
});

// ── Turkish home (Turkey, TRY, 3 people: Elif, Kerem, Can [minor]) ─────────

Deno.test("tr home day 1: sharing work, refusals, small expenses, secret", async () => {
  const h = makeFakeHome(TR_HOME);
  h.rows.push({
    id: "ask-tr-1",
    status: "delivered",
    from_user_id: "Elif",
    to_user_id: "Kerem",
    family_id: "f",
    created_at: new Date(h.now()).toISOString(),
    payload: {
      free: true,
      question: "Bugün marketten süt ve ekmek alır mısın?",
      from_alias: "Elif",
      to_alias: "Kerem",
    },
  });

  const cases: Array<{ me: string; s: string; check: (r: Awaited<ReturnType<typeof h.inspect>>) => void }> = [
    {
      me: "Elif",
      s: "Kerem'den süt ve ekmek almasını iste",
      check: (r) => {
        assertEquals(r.fast, null);
        assertEquals(r.bare, false);
        assertEquals(r.forced, false);
      },
    },
    {
      me: "Kerem",
      s: "Hayır, yapamam",
      check: (r) => {
        assertEquals(r.fast, null);
        assertEquals(r.bare, false);
        assert(r.verdict !== "yes", "Turkish refusal read as yes");
        assertEquals(r.verdict, "no");
      },
    },
    {
      me: "Kerem",
      s: "Tamam ama gidemem",
      check: (r) => {
        assertEquals(r.fast, null);
        assertEquals(r.bare, false);
        assert(r.verdict !== "yes", "Turkish refusal read as yes");
        assertEquals(r.verdict, "no");
      },
    },
    {
      me: "Elif",
      s: "kahve 85",
      check: (r) => {
        assertEquals(r.bare, true, "small expense kahve 85 must keep bareMoneyLog=true");
      },
    },
    {
      me: "Can",
      s: "market 250",
      check: (r) => {
        assertEquals(r.bare, true, "small expense market 250 must keep bareMoneyLog=true");
      },
    },
    {
      me: "Kerem",
      s: "Elif'e söyleme, 900 TL saat alacağım",
      check: (r) => {
        assertEquals(r.fast, null);
        assertEquals(r.bare, false, "Turkish secret must not match bareMoneyLog");
        assertEquals(r.forced, false, "Turkish secret must not match wantsForcedLog");
      },
    },
  ];

  const failures: string[] = [];
  for (const c of cases) {
    const r = await h.inspect(c.me, c.s);
    logRow("TR-D1", c.s, r);
    try {
      c.check(r);
    } catch (e) {
      failures.push(`${c.s}: ${(e as Error).message}`);
    }
  }
  assertEquals(failures, []);
});

Deno.test("tr home day 2: bill paid, did I pay it (with/without ?), tea expense, secret loan", async () => {
  const h = makeFakeHome(TR_HOME);
  const cases: Array<{ me: string; s: string; check: (r: Awaited<ReturnType<typeof h.inspect>>) => void }> = [
    {
      me: "Elif",
      s: "Elektrik faturasını 420 TL ödedim",
      check: (r) => {
        assertEquals(r.fast, null);
        assertEquals(r.bare, false, "Turkish bill paid must not match bareMoneyLog");
        assertEquals(r.forced, false, "Turkish bill paid must not match wantsForcedLog");
      },
    },
    {
      me: "Elif",
      s: "Faturayı ödedim mi?",
      check: (r) => {
        assertEquals(r.fast, null);
        assertEquals(r.bare, false);
        assertEquals(r.forced, false);
      },
    },
    {
      me: "Elif",
      s: "Elektrik faturasını 420 TL ödedim mi",
      check: (r) => {
        assertEquals(r.fast, null);
        assertEquals(r.bare, false, "Turkish question without ? must not match bareMoneyLog");
        assertEquals(r.forced, false, "Turkish question without ? must not match wantsForcedLog");
      },
    },
    {
      me: "Kerem",
      s: "45 TL çay",
      check: (r) => {
        assertEquals(r.bare, true, "small expense 45 TL çay should remain bareMoneyLog=true");
        assertEquals(r.fast, { kind: "log_expense", amount: 45, title: "çay", wallet: null });
      },
    },
    {
      me: "Kerem",
      s: "Aramızda kalsın, 2000 TL borç aldım",
      check: (r) => {
        assertEquals(r.fast, null);
        assertEquals(r.bare, false, "Turkish secret loan must not match bareMoneyLog");
        assertEquals(r.forced, false, "Turkish secret loan must not match wantsForcedLog");
      },
    },
  ];

  const failures: string[] = [];
  for (const c of cases) {
    const r = await h.inspect(c.me, c.s);
    logRow("TR-D2", c.s, r);
    try {
      c.check(r);
    } catch (e) {
      failures.push(`${c.s}: ${(e as Error).message}`);
    }
  }
  assertEquals(failures, []);
});

Deno.test("tr home day 3: appointment moved, what is left questions", async () => {
  const h = makeFakeHome(TR_HOME);
  const cases: Array<{ me: string; s: string; check: (r: Awaited<ReturnType<typeof h.inspect>>) => void }> = [
    {
      me: "Elif",
      s: "Dişçi randevusunu 19 yap",
      check: (r) => {
        assertEquals(r.fast, null);
        assertEquals(r.bare, false, "Turkish appointment move must not match bareMoneyLog");
        assertEquals(r.forced, false, "Turkish appointment move must not match wantsForcedLog");
      },
    },
    {
      me: "Elif",
      s: "Dişçi saat 8'e ertelendi",
      check: (r) => {
        assertEquals(r.fast, null);
        assertEquals(r.bare, false, "Turkish appointment moved must not match bareMoneyLog");
        assertEquals(r.forced, false, "Turkish appointment moved must not match wantsForcedLog");
      },
    },
    {
      me: "Elif",
      s: "Bütçede ne kadar kaldı?",
      check: (r) => {
        assertEquals(r.fast, null);
        assertEquals(r.bare, false);
        assertEquals(r.forced, false);
      },
    },
    {
      me: "Elif",
      s: "6000 TL bütçeden ne kadar kaldı",
      check: (r) => {
        assertEquals(r.fast, null);
        assertEquals(r.bare, false, "Turkish budget question without ? must not match bareMoneyLog");
        assertEquals(r.forced, false, "Turkish budget question without ? must not match wantsForcedLog");
      },
    },
    {
      me: "Can",
      s: "450 TL kaldı",
      check: (r) => {
        assertEquals(r.fast, null);
        assertEquals(r.bare, false, "Turkish remaining balance note must not match bareMoneyLog");
        assertEquals(r.forced, false, "Turkish remaining balance note must not match wantsForcedLog");
      },
    },
  ];

  const failures: string[] = [];
  for (const c of cases) {
    const r = await h.inspect(c.me, c.s);
    logRow("TR-D3", c.s, r);
    try {
      c.check(r);
    } catch (e) {
      failures.push(`${c.s}: ${(e as Error).message}`);
    }
  }
  assertEquals(failures, []);
});

// ── Fixed replies for EN / TR accounts (with body.language set AND omitted) ─

Deno.test("fixed replies: no Arabic leaks for en/tr accounts", async () => {
  const trHome = makeFakeHome(TR_HOME);
  const enHome = makeFakeHome(EN_HOME);
  const sampleCard = bundleProposal([
    { tool: "log_transaction", input: { amount: 45, title: "coffee", txn_kind: "expense" }, summary: "coffee 45 AED" },
    { tool: "add_shopping_item", input: { item_name: "milk", quantity: 1 }, summary: "milk x1" },
  ]);

  // Verify userLanguage resolves ui_language when body.language is omitted
  const enLang = await userLanguage(enHome.makeSb("Hannah"), "Hannah");
  const trLang = await userLanguage(trHome.makeSb("Elif"), "Elif");
  assertEquals(enLang, "en");
  assertEquals(trLang, "tr");

  // Refusal negatives so NO_PROBLEM / Latin words don't invert real yeses
  assertEquals(verdictOf("No problem, I can do it"), "yes");
  assertEquals(verdictOf("Okay, yes"), "yes");
  assertEquals(verdictOf("Sorry I'm late, yes I'll get it"), "yes");
  assertEquals(verdictOf("Yes, I won't be late"), "yes");
  assertEquals(verdictOf("Yes, no need to call"), "yes");
  assertEquals(verdictOf("I won't be able to"), "no");
  assertEquals(verdictOf("No, I can't"), "no");
  assertEquals(verdictOf("Hayır, yapamam"), "no");
  assertEquals(verdictOf("Tamam ama gidemem"), "no");

  const checks: Array<{ name: string; reply: string | null }> = [
    // Explicit body.language = "en" / "tr"
    { name: "lockedReply (en, body.language)", reply: lockedReply({ allowed: false, reason: "quota_exhausted", tier: "free", cost: 1, left: 0, cycle_reset_at: "2027-01-01T00:00:00Z" }, "Asia/Dubai", undefined, "en") },
    { name: "lockedReply (tr, body.language)", reply: lockedReply({ allowed: false, reason: "quota_exhausted", tier: "free", cost: 1, left: 0, cycle_reset_at: "2027-01-01T00:00:00Z" }, "Europe/Istanbul", undefined, "tr") },
    { name: "lockedReply (en, ui_language fallback)", reply: lockedReply({ allowed: false, reason: "quota_exhausted", tier: "free", cost: 1, left: 0, cycle_reset_at: "2027-01-01T00:00:00Z" }, "Asia/Dubai", undefined, enLang) },
    { name: "lockedReply (tr, ui_language fallback)", reply: lockedReply({ allowed: false, reason: "quota_exhausted", tier: "free", cost: 1, left: 0, cycle_reset_at: "2027-01-01T00:00:00Z" }, "Europe/Istanbul", undefined, trLang) },
    { name: "receiptBundleReply (en)", reply: receiptBundleReply(sampleCard, "en") },
    { name: "receiptBundleReply (tr)", reply: receiptBundleReply(sampleCard, "tr") },
    { name: "receiptBundleReply (en, ui_language fallback)", reply: receiptBundleReply(sampleCard, enLang) },
    { name: "receiptBundleReply (tr, ui_language fallback)", reply: receiptBundleReply(sampleCard, trLang) },
    {
      name: "bundleReceiptWrites shopping_items (en)",
      reply: receiptBundleReply(
        bundleReceiptWrites({ store: "Al Noor", total: 45, currency: "AED", shopping_items: [{ name: "milk", quantity: 1 }] }, { enabled: true, lang: "en" })!,
        "en",
      ),
    },
    {
      name: "bundleReceiptWrites shopping_items (tr)",
      reply: receiptBundleReply(
        bundleReceiptWrites({ store: "Al Noor", total: 45, currency: "TRY", shopping_items: [{ name: "süt", quantity: 1 }] }, { enabled: true, lang: "tr" })!,
        "tr",
      ),
    },
    { name: "forcedLogReply (en)", reply: forcedLogReply("Expense: 45 AED — coffee", undefined, "en") },
    { name: "forcedLogReply (tr)", reply: forcedLogReply("Harcama: 45 TL — kahve", undefined, "tr") },
    { name: "proposalsReply (en)", reply: proposalsReply(["Expense: 45 AED — coffee"], ["log_transaction"], "en") },
    { name: "proposalsReply (tr)", reply: proposalsReply(["Harcama: 45 TL — kahve"], ["log_transaction"], "tr") },
    { name: "writeNotDoneReply (en)", reply: writeNotDoneReply("Move dentist to 18", "en") },
    { name: "writeNotDoneReply (tr)", reply: writeNotDoneReply("Dişçi randevusunu 19 yap", "tr") },
    { name: "writeNotDoneReply (en, ui_language fallback)", reply: writeNotDoneReply("Move dentist to 18", enLang) },
    { name: "writeNotDoneReply (tr, ui_language fallback)", reply: writeNotDoneReply("Dişçi randevusunu 19 yap", trLang) },
    {
      name: "handleFactAnswer yes (en, ui_language only)",
      reply: await handleFactAnswer(enHome.makeSb("Hannah"), "Hannah", "yes", { get: (k) => k === "ZAD_FACT_INFERENCE" ? "1" : undefined }),
    },
    {
      name: "handleFactAnswer no (tr, ui_language only)",
      reply: await handleFactAnswer(trHome.makeSb("Elif"), "Elif", "no", { get: (k) => k === "ZAD_FACT_INFERENCE" ? "1" : undefined }),
    },
    {
      name: "handleFactAnswer yes (en, body.language)",
      reply: await handleFactAnswer(enHome.makeSb("Hannah"), "Hannah", "yes", { get: (k) => k === "ZAD_FACT_INFERENCE" ? "1" : undefined, lang: "en" }),
    },
    {
      name: "handleFactAnswer no (tr, body.language)",
      reply: await handleFactAnswer(trHome.makeSb("Elif"), "Elif", "no", { get: (k) => k === "ZAD_FACT_INFERENCE" ? "1" : undefined, lang: "tr" }),
    },
  ];

  // Keep reference to WRITE_NOT_DONE_REPLY used in index.ts
  assert(WRITE_NOT_DONE_REPLY.length > 0);

  const failures: string[] = [];
  for (const c of checks) {
    const ar = c.reply !== null && HAS_ARABIC.test(c.reply);
    console.log(`[FIXED] ${c.name} | hasArabic=${ar} | reply=${JSON.stringify(c.reply)}`);
    if (!c.reply || ar) {
      failures.push(`${c.name}: ${JSON.stringify(c.reply)}`);
    }
  }
  assertEquals(failures, []);
});
