// One made-up family, one fake database and the real tool, for the exams of the family day (familyCompound_test.ts,
// familySaid_test.ts). Nothing here is a real customer.
import type { MeshMember } from "../_shared/familyAgentMesh.ts";
import { type DayHandoffPort, execFamilyDay } from "./familyDayTool.ts";
import type { Act } from "./familyDayMine.ts";
import { freshContext, validatePlanFamilyDay } from "./validators.ts";

export type Row = Record<string, unknown>;
export const DAD = "11111111-1111-4111-8111-111111111111"; // the caller
export const MOM = "22222222-2222-4222-8222-222222222222";
export const GRAN = "33333333-3333-4333-8333-333333333333";
export const KID = "44444444-4444-4444-8444-444444444444"; // nine years old
export const day = "2026-12-30";
Date.now = () => Date.parse("2026-12-29T07:00:00Z"); // the day before, nine in the morning in Cairo

export const MED = "دواء الضغط", DOCTOR = "دكتور الأطفال", OUTING = "خروجة العيلة";
export const appt = (title: string, at: string, more: Row = {}): Row => ({
  id: `a-${title}-${at}`, title, kind: "personal", user_id: DAD, status: "upcoming", for_person: null, expected_cost: null,
  starts_at: `${day}T${at}:00+02:00`, ...more,
});
export const doctor = (more: Row = {}) => appt(DOCTOR, "17:00", { kind: "medical", for_person: "يوسف", expected_cost: 300, ...more });
export const outing = appt(OUTING, "19:30", { expected_cost: 400 });
/** Two doses a day and two left: enough for today, nothing for tomorrow. */
export const med = (more: Row = {}): Row => ({
  id: "m1", user_id: DAD, name: MED, for_person: "تيتا", dose_times: null, remaining_quantity: 2, daily_dose_count: 2, units_per_dose: 1,
  is_private: false, ...more,
});
export const milk: Row = { item_id: "s1", item_name: "لبن", days_left: 1, confidence: "known" };

export interface House {
  appts?: Row[];
  /** The house driver's trips; the driver exists when this is set. */
  trips?: Array<[string, string]>;
  meds?: Row[];
  stock?: Row[];
  /** What the family paid last time. */
  bought?: Array<[string, number]>;
  ride?: number;
  /** In hand until payday. The state itself answers with this less the fees of the coming appointments, as production does. */
  available?: number | null;
  /** Older messages of the caller: [when, words]. */
  heard?: Array<[string, string]>;
  /** Tasks the refill chain opened: [medicine id, member id]. */
  refills?: Array<[string, string]>;
  /** Sleep hours each member agreed to share. */
  sleep?: Record<string, [string, string]>;
  /** The caller has no home on Zad. */
  solo?: boolean;
  /** Members who have no account in this home. */
  gone?: string[];
  /** The caller's own zad_household_members rows. */
  people?: Row[];
  /** Already on the shopping list. */
  list?: string[];
  /** The chat tool that refuses. */
  refuses?: string;
  /** The caller's account is a minor's. */
  minor?: boolean;
  /** Open or answered agent_ask rows. */
  asks?: Row[];
  /** Open home matter notes in zad_memory. */
  memories?: Row[];
  /** Past errand handoffs (for 7-day fairness load). */
  pastErrands?: Row[];
  /** Past family chores (for 7-day fairness load). */
  pastChores?: Row[];
  /** Chat runs, newest first. */
  runs?: Row[];
}

export function family(h: House) {
  const who: Array<[string, string, string, MeshMember["memberKind"]]> = [
    [DAD, "admin", "بابا", "parent"], [MOM, "member", "ماما", "parent"], [GRAN, "member", "تيتا", "elder"], [KID, "child", "يوسف", "child"],
  ];
  const here = h.solo ? [] : who.filter(([id]) => !h.gone?.includes(id));
  const paid = h.bought ?? [], hand = h.available === undefined ? 800 : h.available;
  const fees = (h.appts ?? []).filter((a) => Number(a.expected_cost) > 0).map((a) => ({ kind: "appointment", title: a.title, amount: a.expected_cost, appointment_id: a.id }));
  const reserved = fees.reduce((n, f) => n + Number(f.amount), 0);
  const tables: Record<string, Row[]> = {
    family_members: here.map(([user_id, role, alias]) => ({ user_id, role, alias, family_id: "fam", is_home: true })),
    zad_users: who.map(([id]) => ({
      id, timezone: "Africa/Cairo", country: "EG", share_rest_times: !!h.sleep?.[id],
      sleep_bed: h.sleep?.[id]?.[0] ?? null, sleep_wake: h.sleep?.[id]?.[1] ?? null,
    })),
    zad_shopping_list: (h.list ?? []).map((item_name) => ({ item_name, is_purchased: false })),
    zad_household_members: [
      ...(h.solo ? [] : [{ linked_user_id: KID, kind: "child", archived_at: null }]),
      ...(h.people ?? []).map((p) => ({ user_id: DAD, linked_user_id: null, archived_at: null, relation: null, birth_year: null, family_member_id: null, ...p })),
    ],
    family_groups: [{ id: "fam", two_ok_above: null }],
    zad_household_staff: h.trips ? [{ id: "d1", family_id: "fam", kind: "driver", label: "السواق", user_id: "driver" }] : [],
    zad_trips: (h.trips ?? []).map(([title, at]) => ({
      id: `t-${title}`, title, at: `${day}T${at}:00+02:00`, staff_id: "d1", family_id: "fam", status: "pending",
    })),
    zad_appointments: h.appts ?? [],
    zad_pharmacy_items: h.meds ?? [],
    zad_chat_turns: (h.heard ?? []).map(([created_at, text]) => ({ user_id: DAD, role: "user", text, created_at })),
    family_chores: [
      ...(h.refills ?? []).map(([source_ref, assigned_to]) => ({
        family_id: "fam", source_kind: "medicine_refill", source_ref, assigned_to, is_completed: false, completed_at: null, response_status: "pending",
      })),
      ...(h.pastChores ?? []),
    ],
    zad_purchases: paid.map(([name, price], i) => ({
      user_id: DAD, transaction_id: `p${i}`, created_at: "2026-12-01T10:00:00Z", lines: [{ name, price, quantity: 1, unit: "عبوة" }],
    })),
    zad_transactions: [
      ...paid.map(([title, amount], i) => ({ id: `p${i}`, user_id: DAD, title, amount, is_expense: true, currency: "EGP", created_at: "2026-12-01T10:00:00Z" })),
      ...(h.ride ? [{ id: "r1", user_id: DAD, title: "أوبر", amount: h.ride, is_expense: true, currency: "EGP", created_at: "2026-12-10T10:00:00Z" }] : []),
    ],
    zad_agent_handoffs: [...(h.asks ?? []), ...(h.pastErrands ?? [])],
    zad_memory: h.memories ?? [],
    zad_brain_runs: h.runs ?? [],
  };
  const rpcs: Record<string, unknown> = {
    zad_budget_state: { available: hand === null ? null : hand - reserved, days_left: 6, currency: "EGP", committed: reserved, committed_items: fees },
    zad_pantry_runout_for: h.stock ?? [],
    zad_is_minor_user: !!h.minor,
  };
  const wrote: string[] = [], did: Array<{ tool: string; input: Row }> = [];
  const act: Act = (tool, input) => (did.push({ tool, input }), Promise.resolve(tool === h.refuses ? "مرفوض: الباب رفض" : "تم"));
  const sb = {
    from: (table: string) => {
      let rows = tables[table] ?? [], single = false;
      const b: Record<string, unknown> = {};
      const keep = (f: (r: Row) => boolean) => (rows = rows.filter(f), b);
      for (const m of ["select", "order", "limit", "or"]) b[m] = () => b;
      b.eq = (c: string, v: unknown) => keep((r) => r[c] === v);
      b.neq = (c: string, v: unknown) => keep((r) => r[c] !== v);
      b.in = (c: string, v: unknown[]) => keep((r) => v.includes(r[c]));
      b.is = (c: string, v: unknown) => keep((r) => (r[c] ?? null) === v);
      b.not = (c: string, _op: string, v: unknown) => keep((r) => (r[c] ?? null) !== v);
      b.gte = (c: string, v: string) => keep((r) => String(r[c]) >= v);
      b.gt = (c: string, v: string) => keep((r) => String(r[c] ?? "") > v);
      b.lte = (c: string, v: string) => keep((r) => String(r[c]) <= v);
      b.like = (c: string, pat: string) => {
        const re = new RegExp("^" + pat.replace(/[.*+?^${}()|[\]\\]/g, "\\$&").replace(/%/g, ".*") + "$");
        return keep((r) => re.test(String(r[c] ?? "")));
      };
      for (const m of ["insert", "update", "upsert", "delete"]) b[m] = () => (wrote.push(table), b);
      b.maybeSingle = () => (single = true, b);
      b.then = (ok: (v: unknown) => unknown) => Promise.resolve({ data: single ? rows[0] ?? null : rows, error: null }).then(ok);
      return b;
    },
    rpc: (fn: string) => Promise.resolve({ data: rpcs[fn] ?? null, error: null }),
    // deno-lint-ignore no-explicit-any
  } as any;

  const members: MeshMember[] = here.map(([userId, role, alias, memberKind]) => ({
    userId, memberId: `m-${userId[0]}`, alias, role, chatId: null, familyId: "fam", memberKind, birthYear: null, childMode: memberKind === "child",
    relation: userId === MOM ? "wife" : null,
  }));
  const sent: Row[] = [];
  const port: DayHandoffPort = {
    household: () => Promise.resolve(h.solo ? null : { sender: members[0], members }),
    insert: (r) => (sent.push({ ...r, status: "pending" } as unknown as Row), Promise.resolve(null)),
    dayParts: (from, d) =>
      Promise.resolve(
        sent.filter((r) => r.from_user_id === from && (r.payload as Row).day === d).toReversed()
          .map((r) => ({ to: String(r.to_user_id), status: String(r.status), message: String((r.payload as Row).message) })),
      ),
  };
  /** As the chat runs it: the validator, then the tool. [words] is the customer's message of this turn. */
  const call = async (input: Row, words?: string) => {
    const ctx = { ...freshContext(DAD), said: words }, v = await validatePlanFamilyDay(input, {}, ctx);
    const text = v.ok ? await execFamilyDay(sb, DAD, input, ctx, port, act) : `مرفوض: ${v.reason}`;
    if (words) tables.zad_chat_turns.unshift({ user_id: DAD, role: "user", text: words, created_at: new Date(Date.now()).toISOString() });
    return text;
  };
  return {
    sb,
    port,
    act,
    /** [said] is what the model moved from [words] into the tool's fields. */
    plan: (said?: Row, words?: string) => call({ day, action: "plan", ...(said && { said }) }, words),
    yes: (shown: string, said?: Row, option?: number) =>
      call({ day, action: "apply", plan_key: shown.match(/plan_key=(\S+)/)?.[1] ?? "none", ...(option !== undefined && { option }), ...(said && { said }) }, "اه"),
    answer: (to: string, status: string) => sent.filter((r) => r.to_user_id === to).forEach((r) => r.status = status),
    /** What each person was sent, word for word. */
    toldTo: (id?: string) => sent.filter((r) => !id || r.to_user_id === id).map((r) => String((r.payload as Row).message)).join("\n"),
    sentTo: () => sent.map((r) => r.to_user_id),
    /** Tables the tool itself wrote to. */
    wrote,
    /** Chat tools it ran for the caller. */
    did,
  };
}

/** The lines that say who brings [item]: not the clash, money, reason, option, missing-fact or parts lines. */
export const errands = (text: string, item = MED) =>
  text.split("\n").filter((l) => l.includes(item) && !/^(- )?(إجمالي|الفلوس|السبب|اختيار تاني|ناقصني|محسوب من كلامك|متسجّل أصلاً|أجزاء الأفراد|بلّغ|نصيب العميل)/.test(l));
export const NOT_FINE = /مفيش تعارض|كله تمام/;
