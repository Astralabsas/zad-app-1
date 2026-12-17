/**
 * 4-Person Family Community Customer Simulation Suite (E2E Deno Test)
 *
 * Exercises real production modules across `zad-brain`, `zad-telegram-bot`, and `_shared`
 * with a stateful in-memory family database representing 4 interacting personas:
 *   1. الأب (ميرو)   — Admin/caregiver: English+TRY Locale Lock on Telegram, Concor 2.5 update for Mony,
 *                     relay "ابعت لماما اللي هي موني...", clashing appointment + outing caregiver ranking,
 *                     recurring obligation awareness, and clean Telegram output (zero `**`).
 *   2. الأم (موني)  — Shared medicine visibility (`buildSnapshot`/`buildFamilySnapshot`),
 *                     PRN/one-time medicine (`is_recurring = false`) not triggering low-stock nags,
 *                     and no age re-ask when already known in snapshot.
 *   3. الأخ (كريم)  — Free adult backup caregiver candidate + strict privacy enforcement
 *                     (zero leak of balance, savings_goal, tasbiha, or unconsented medicines).
 *   4. الابن (يوسف) — Child permission boundaries (`CHILD_BLOCKED_TOOLS`) + minor sees own chores only.
 *
 * Run:
 *   deno test -A scripts/qa/family_community_sim.ts
 */

import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import {
  detectDialectFromText,
  normalizeLockedLanguage,
  resolveDialect,
} from "../../supabase/functions/_shared/dialect.ts";
import {
  decideRelay,
  type FamilyPartner,
  RELAY_DAILY_CAP,
  resolvePartner,
} from "../../supabase/functions/_shared/familyRelay.ts";
import { isMinorAccount } from "../../supabase/functions/_shared/minor.ts";
import { stripRawMarkdown } from "../../supabase/functions/zad-telegram-bot/cleanOutput.ts";
import {
  agentTurnPayload,
  detectTextLanguage,
  resolveTurnLanguageFromState,
} from "../../supabase/functions/zad-telegram-bot/turnPayload.ts";
import {
  buildChatSystemPrompt,
  buildSnapshot,
  groqSystemFor,
  promptSnapshot,
  runTool,
} from "../../supabase/functions/zad-brain/index.ts";
import { buildFamilySnapshot } from "../../supabase/functions/zad-brain/snapshotFamily.ts";
import { conversationProfile } from "../../supabase/functions/zad-brain/persona.ts";
import {
  buildCandidates,
  commitmentCandidates,
  driverDispatchPrompt,
  paydayCandidate,
  pickBackupMember,
} from "../../supabase/functions/zad-brain/awareWiring.ts";
import {
  affiliateDisclosure,
  buildAffiliateBasketItems,
} from "../../supabase/functions/zad-brain/affiliateBasket.ts";
import {
  crowdRestockLine,
  runFamilyAware,
} from "../../supabase/functions/zad-brain/familyAwareWiring.ts";
import {
  CHILD_BLOCKED_TOOLS,
  freshContext,
  isChildSnapshot,
  validateTool,
} from "../../supabase/functions/zad-brain/validators.ts";

type Row = Record<string, unknown>;

const FAMILY_ID = "fam-community-0001";
const DAD_ID = "11111111-1111-4111-8111-111111111111"; // الأب (ميرو)
const MOM_ID = "22222222-2222-4222-8222-222222222222"; // الأم (موني)
const BRO_ID = "33333333-3333-4333-8333-333333333333"; // الأخ (كريم)
const KID_ID = "44444444-4444-4444-8444-444444444444"; // الابن (يوسف)

interface SimEnv {
  tables: Record<string, Row[]>;
  intents: Array<{ kind: string; userId: string; rowId: string }>;
  // deno-lint-ignore no-explicit-any
  sb: any;
}

function createFamilySimEnv(now = new Date("2026-12-17T10:00:00Z")): SimEnv {
  const todayIso = now.toISOString();
  const tables: Record<string, Row[]> = {
    zad_users: [
      { id: DAD_ID, country: "SA", currency: "TRY", gender: "male", name: "ميرو", cycle_start_day: 1 },
      { id: MOM_ID, country: "SA", currency: "SAR", gender: "female", name: "موني", cycle_start_day: 1 },
      { id: BRO_ID, country: "SA", currency: "SAR", gender: "male", name: "كريم", cycle_start_day: 1 },
      { id: KID_ID, country: "SA", currency: "SAR", gender: "male", name: "يوسف", cycle_start_day: 1 },
    ],
    zad_customer_profile: [
      { user_id: DAD_ID, preferred_name: "ميرو", gender: "male", household_role: "son", birth_year: 1986, preferred_dialect: "SA" },
      { user_id: MOM_ID, preferred_name: "موني", gender: "female", household_role: "mother", birth_year: 1960, preferred_dialect: "EG" },
      { user_id: BRO_ID, preferred_name: "كريم", gender: "male", household_role: "brother", birth_year: 1994, preferred_dialect: "SA" },
      { user_id: KID_ID, preferred_name: "يوسف", gender: "male", household_role: "child", birth_year: 2016, preferred_dialect: "SA" },
    ],
    family_members: [
      { id: "fm-dad", family_id: FAMILY_ID, is_home: true, user_id: DAD_ID, role: "admin", alias: "ميرو", balance: 1500, savings_goal: 5000, daily_limit: null, weekly_limit: null, last_seen_at: todayIso },
      { id: "fm-mom", family_id: FAMILY_ID, is_home: true, user_id: MOM_ID, role: "member", alias: "موني", balance: 9876, savings_goal: 4321, daily_limit: null, weekly_limit: null, last_seen_at: todayIso },
      { id: "fm-bro", family_id: FAMILY_ID, is_home: true, user_id: BRO_ID, role: "member", alias: "كريم", balance: 8888, savings_goal: 7777, daily_limit: null, weekly_limit: null, last_seen_at: todayIso },
      { id: "fm-kid", family_id: FAMILY_ID, is_home: true, user_id: KID_ID, role: "child", alias: "يوسف", balance: 45, savings_goal: 150, daily_limit: 20, weekly_limit: 100, last_seen_at: todayIso },
    ],
    zad_persons: [
      { id: "p-dad", household_id: FAMILY_ID, display_name: "ميرو", kind: "adult", birth_year: 1986, linked_user_id: DAD_ID, archived_at: null },
      { id: "p-mom", household_id: FAMILY_ID, display_name: "موني", kind: "adult", birth_year: 1960, linked_user_id: MOM_ID, archived_at: null },
      { id: "p-bro", household_id: FAMILY_ID, display_name: "كريم", kind: "adult", birth_year: 1994, linked_user_id: BRO_ID, archived_at: null },
      { id: "p-kid", household_id: FAMILY_ID, display_name: "يوسف", kind: "child", birth_year: 2016, linked_user_id: KID_ID, archived_at: null },
    ],
    zad_person_relations: [
      { viewer_person_id: "p-dad", person_id: "p-mom", relation: "mother", label: "الأم", source: "user" },
      { viewer_person_id: "p-dad", person_id: "p-bro", relation: "brother", label: "الأخ", source: "user" },
      { viewer_person_id: "p-dad", person_id: "p-kid", relation: "son", label: "الابن", source: "user" },
    ],
    zad_household_members: [
      { id: "hm-dad", user_id: DAD_ID, display_name: "ميرو", kind: "self", relation: null, birth_year: 1986, linked_user_id: DAD_ID, person_id: "p-dad", family_member_id: "fm-dad", archived_at: null },
      { id: "hm-mom", user_id: DAD_ID, display_name: "موني", kind: "adult", relation: "mother", birth_year: 1960, linked_user_id: MOM_ID, person_id: "p-mom", family_member_id: "fm-mom", archived_at: null },
      { id: "hm-bro", user_id: DAD_ID, display_name: "كريم", kind: "adult", relation: "brother", birth_year: 1994, linked_user_id: BRO_ID, person_id: "p-bro", family_member_id: "fm-bro", archived_at: null },
      { id: "hm-kid", user_id: DAD_ID, display_name: "يوسف", kind: "child", relation: "son", birth_year: 2016, linked_user_id: KID_ID, person_id: "p-kid", family_member_id: "fm-kid", archived_at: null },
    ],
    zad_family_shares: [
      { family_id: FAMILY_ID, owner_id: MOM_ID, viewer_id: DAD_ID, scope: "medicines", status: "granted" },
      { family_id: FAMILY_ID, owner_id: MOM_ID, viewer_id: DAD_ID, scope: "pantry", status: "granted" },
      // Brother did NOT grant medicines scope -> must NEVER leak to Dad or Mom
      { family_id: FAMILY_ID, owner_id: BRO_ID, viewer_id: DAD_ID, scope: "medicines", status: "pending" },
      { family_id: FAMILY_ID, owner_id: BRO_ID, viewer_id: MOM_ID, scope: "medicines", status: "pending" },
    ],
    zad_pharmacy_items: [
      {
        id: "med-mony-concor",
        user_id: MOM_ID,
        name: "Concor",
        dosage: "5",
        dose_times: "08:00",
        remaining_quantity: 1,
        daily_dose_count: 1,
        units_per_dose: 1,
        unit: "قرص",
        category: "ضغط",
        for_person: null,
        is_recurring: true,
      },
      {
        id: "med-mony-prn",
        user_id: MOM_ID,
        name: "Panadol Extra",
        dosage: "500mg",
        dose_times: null,
        remaining_quantity: 1,
        daily_dose_count: 1,
        units_per_dose: 1,
        unit: "شريط",
        category: "مسكن",
        for_person: null,
        is_recurring: false,
      },
      {
        id: "med-bro-private",
        user_id: BRO_ID,
        name: "SecretBroMed",
        dosage: "20mg",
        dose_times: "21:00",
        remaining_quantity: 5,
        daily_dose_count: 1,
        units_per_dose: 1,
        unit: "قرص",
        category: "عام",
        for_person: null,
        is_recurring: true,
      },
    ],
    zad_obligations: [
      { id: "obl-rent", user_id: DAD_ID, title: "إيجار البيت", amount: 18000, kind: "rent", due_day: 18, due_date: "2026-12-18", recurrence: "monthly", confirmed: true, active: true, provider: null },
      { id: "obl-net", user_id: DAD_ID, title: "فاتورة الإنترنت", amount: 650, kind: "utility", due_day: 19, due_date: "2026-12-19", recurrence: "monthly", confirmed: true, active: true, provider: null },
    ],
    zad_transactions: [],
    family_chores: [
      { id: "ch-kid-1", family_id: FAMILY_ID, title: "ترتيب السرير", assigned_to: "fm-kid", due_date: "2026-12-17", reward_amount: 10, is_completed: false, created_at: todayIso },
      { id: "ch-bro-1", family_id: FAMILY_ID, title: "توصيل الطلبات", assigned_to: "fm-bro", due_date: "2026-12-17", reward_amount: 0, is_completed: true, created_at: todayIso },
      { id: "ch-dad-1", family_id: FAMILY_ID, title: "سداد الكهرباء", assigned_to: "fm-dad", due_date: "2026-12-17", reward_amount: 0, is_completed: false, created_at: todayIso },
    ],
    family_goals: [
      { id: "goal-fam", family_id: FAMILY_ID, target_amount: 10000, current_amount: 4200, month_year: "2026-12", reward_suggestion: "رحلة عائلية", created_at: todayIso },
    ],
    family_tasbiha: [
      { family_id: FAMILY_ID, user_id: DAD_ID, tree_name: "شجرة_ميرو", level: 3, score: 30, total_clicks: 15, streak_days: 3, is_mature: false, last_tasbih_at: todayIso },
      { family_id: FAMILY_ID, user_id: MOM_ID, tree_name: "شجرة_موني_الخاصة", level: 5, score: 99, total_clicks: 50, streak_days: 7, is_mature: true, last_tasbih_at: todayIso },
      { family_id: FAMILY_ID, user_id: BRO_ID, tree_name: "شجرة_كريم_الخاصة", level: 4, score: 77, total_clicks: 40, streak_days: 5, is_mature: false, last_tasbih_at: todayIso },
    ],
    zad_appointments: [
      { id: "appt-dad-med", user_id: DAD_ID, title: "دكتور قلب موني", starts_at: "2026-12-18T09:00:00Z", kind: "medical", for_person: "موني", status: "upcoming" },
      { id: "appt-dad-out", user_id: DAD_ID, title: "مشوار توصيل أوراق", starts_at: "2026-12-18T09:15:00Z", kind: "other", for_person: "موني", status: "upcoming" },
      { id: "appt-mom-busy", user_id: MOM_ID, title: "جلسة علاج طبيعي", starts_at: "2026-12-18T09:10:00Z", kind: "medical", for_person: null, status: "upcoming" },
    ],
    // Pre-seeded fresh weather cache so buildSnapshot never hits external Open-Meteo over network.
    zad_weather_cache: [
      {
        place_key: "24.7,46.7",
        label: "الرياض",
        lat: 24.7,
        lon: 46.7,
        days: [{ date: "2026-12-17", code: 0, label: "صافي", max: 22, min: 11, rain_mm: 0, wind_kmh: 8 }],
        fetched_at: todayIso,
      },
    ],
    app_notifications: [],
    zad_family_council_sessions: [],
    zad_family_council_votes: [],
    zad_household_staff: [
      { id: "st-dad-driver", family_id: FAMILY_ID, user_id: "55555555-5555-4555-8555-555555555555", kind: "driver", label: "أبو خالد", created_at: todayIso },
      { id: "st-driver-unclaimed", family_id: FAMILY_ID, user_id: null, kind: "driver", label: "سائق جديد", created_at: todayIso },
    ],
    zad_trips: [],
    zad_shopping_list: [],
    zad_affiliate_offers: [],
    zad_crowd_optouts: [],
    zad_restock_observations: [],
    zad_crowd_price_index: [],
  };

  const intents: Array<{ kind: string; userId: string; rowId: string }> = [];

  const builder = (table: string) => {
    const filters: Array<(r: Row) => boolean> = [];
    let selectedCols: string[] | null = null;
    let single = false;
    let pending: Row[] | null = null;
    const b: Record<string, unknown> = {};

    b.select = (s: string, opts?: { count?: string; head?: boolean }) => {
      if (!opts?.head && s && s !== "*") {
        selectedCols = s.split(",").map((c) => c.trim().split(":")[0].replace(/\(.*\)$/, ""));
      }
      return b;
    };
    b.eq = (c: string, v: unknown) => (filters.push((r) => r[c] === v), b);
    b.neq = (c: string, v: unknown) => (filters.push((r) => r[c] !== v), b);
    b.is = (c: string, v: unknown) => (filters.push((r) => (v === null ? r[c] == null : r[c] === v)), b);
    b.in = (c: string, vs: unknown[]) => (filters.push((r) => vs.includes(r[c])), b);
    b.not = (c: string, op: string, v: unknown) => {
      if (op === "is" && v === null) filters.push((r) => r[c] != null);
      return b;
    };
    for (const m of ["order", "limit", "gt", "gte", "lt", "lte", "or", "like", "ilike", "contains"]) {
      b[m] = () => b;
    }
    b.maybeSingle = () => (single = true, b);
    b.single = () => (single = true, b);
    b.insert = (row: Row | Row[]) => {
      const list = (Array.isArray(row) ? row : [row]).map((r) => ({ id: crypto.randomUUID(), ...r }));
      (tables[table] ??= []).push(...list);
      pending = list;
      return b;
    };
    b.update = (patch: Row) => {
      b.then = (ok: (v: unknown) => unknown) => {
        const hit = (tables[table] ?? []).filter((r) => filters.every((f) => f(r)));
        for (const r of hit) Object.assign(r, patch);
        return ok({ data: single ? hit[0] ?? null : hit, error: null });
      };
      return b;
    };
    b.upsert = (row: Row | Row[], opts?: { onConflict?: string }) => {
      const tbl = (tables[table] ??= []);
      const conflictKeys = (opts?.onConflict ?? "").split(",").map((k) => k.trim()).filter(Boolean);
      const list = Array.isArray(row) ? row : [row];
      const out: Row[] = [];
      for (const item of list) {
        const hit = conflictKeys.length
          ? tbl.find((r) => conflictKeys.every((k) => r[k] === item[k]))
          : undefined;
        if (hit) {
          Object.assign(hit, item);
          out.push(hit);
        } else {
          const created = { id: crypto.randomUUID(), ...item };
          tbl.push(created);
          out.push(created);
        }
      }
      pending = out;
      return b;
    };
    b.then = (ok: (v: unknown) => unknown) => {
      const matched = pending ?? (tables[table] ?? []).filter((r) => filters.every((f) => f(r)));
      const projected = selectedCols && !pending
        ? matched.map((r) => Object.fromEntries(selectedCols!.map((c) => [c, r[c]])))
        : matched;
      return Promise.resolve({
        data: single ? projected[0] ?? null : projected,
        count: matched.length,
        error: null,
      }).then(ok);
    };
    return b;
  };

  const sb = {
    from: (table: string) => builder(table),
    rpc: (name: string, args: Record<string, unknown> = {}) => {
      if (name === "zad_active_user_ids") {
        return Promise.resolve({ data: [DAD_ID, MOM_ID, BRO_ID, KID_ID], error: null });
      }
      if (name === "zad_is_minor_user") {
        return Promise.resolve({ data: args.p_who === KID_ID, error: null });
      }
      if (name === "zad_family_share_granted") {
        const ok = (tables.zad_family_shares ?? []).some((s) =>
          s.owner_id === args.p_owner &&
          s.viewer_id === args.p_viewer &&
          s.status === "granted" &&
          (!args.p_scope || s.scope === args.p_scope)
        );
        return Promise.resolve({ data: ok, error: null });
      }
      if (name === "zad_budget_state") {
        const uid = String(args.p_user ?? DAD_ID);
        const isDad = uid === DAD_ID;
        const committed = isDad ? 18650 : 0;
        const monthlyLimit = isDad ? 30000 : 10000;
        const spent = isDad ? 4000 : 500;
        const remaining = monthlyLimit - spent;
        const available = remaining - committed;
        return Promise.resolve({
          data: {
            currency: isDad ? "TRY" : "SAR",
            country: "SA",
            timezone: "Asia/Riyadh",
            monthly_limit: monthlyLimit,
            spent,
            income: monthlyLimit,
            remaining,
            available,
            committed,
            committed_items: isDad
              ? [
                { title: "إيجار البيت", amount: 18000, kind: "rent", next_due: "2026-12-18" },
                { title: "فاتورة الإنترنت", amount: 650, kind: "utility", next_due: "2026-12-19" },
              ]
              : [],
            next_obligation_due: isDad
              ? { title: "إيجار البيت", amount: 18000, next_due: "2026-12-18" }
              : null,
            cycle_start: "2026-12-01",
            cycle_end: "2027-01-01",
            cycle_length_days: 31,
            days_elapsed: 17,
            days_left: 14,
            threat: "CAREFUL",
            computed_at: todayIso,
          },
          error: null,
        });
      }
      if (name === "zad_commit_intent") {
        const it = args.p_intent as Row;
        const p = it.payload as Row;
        const uid = String(it.user_id);
        const canWriteMed = (owner: unknown) =>
          owner === uid ||
          (tables.zad_family_shares ?? []).some((s) =>
            s.viewer_id === uid && s.owner_id === owner && s.scope === "medicines" && s.status === "granted"
          );

        if (it.kind === "pharmacy.updated") {
          const meds = (tables.zad_pharmacy_items ??= []);
          const row = meds.find((r) => r.id === p.item_id);
          if (!row || !canWriteMed(row.user_id)) {
            return Promise.resolve({ data: { ok: false, reason: "item_not_found" }, error: null });
          }
          Object.assign(row, p.patch as Row);
          intents.push({ kind: "pharmacy.updated", userId: uid, rowId: String(row.id) });
          return Promise.resolve({ data: { ok: true, duplicate: false, row_id: row.id, payload: { after: row } }, error: null });
        }
        if (it.kind === "pharmacy.added") {
          const owner = p.owner_id ?? uid;
          if (!canWriteMed(owner)) {
            return Promise.resolve({ data: { ok: false, reason: "member_not_granted" }, error: null });
          }
          const row = { id: crypto.randomUUID(), user_id: owner, ...p };
          (tables.zad_pharmacy_items ??= []).push(row);
          intents.push({ kind: "pharmacy.added", userId: uid, rowId: row.id });
          return Promise.resolve({ data: { ok: true, duplicate: false, row_id: row.id, payload: { after: row } }, error: null });
        }
        if (it.kind === "transaction.logged") {
          const row = { id: crypto.randomUUID(), user_id: uid, ...p, created_at: todayIso };
          (tables.zad_transactions ??= []).push(row);
          intents.push({ kind: "transaction.logged", userId: uid, rowId: row.id });
          return Promise.resolve({ data: { ok: true, duplicate: false, row_id: row.id, payload: { after: row } }, error: null });
        }
        if (it.kind === "settings.cycle_start_set") {
          const u = (tables.zad_users ?? []).find((r) => r.id === uid);
          if (!u) return Promise.resolve({ data: { ok: false, reason: "user_not_found" }, error: null });
          u.cycle_start_day = p.day;
          intents.push({ kind: "settings.cycle_start_set", userId: uid, rowId: uid });
          return Promise.resolve({ data: { ok: true, duplicate: false, row_id: uid, payload: { after: { cycle_start_day: p.day } } }, error: null });
        }
        if (it.kind === "money.limit_set") {
          const u = (tables.zad_users ?? []).find((r) => r.id === uid);
          if (!u) return Promise.resolve({ data: { ok: false, reason: "user_not_found" }, error: null });
          u.monthly_limit = p.amount;
          u.limit_confirmed_at = todayIso;
          intents.push({ kind: "money.limit_set", userId: uid, rowId: uid });
          return Promise.resolve({ data: { ok: true, duplicate: false, row_id: uid, payload: { after: { monthly_limit: p.amount } } }, error: null });
        }
      }
      return Promise.resolve({ data: null, error: null });
    },
  };

  return { tables, intents, sb };
}

// ============================================================================
// 1. الأب (ميرو): English+TRY Locale Lock, Concor 2.5 SSoT, Relay, Caregiver Ranking, Obligations, Clean Telegram
// ============================================================================

Deno.test("Persona 1 (الأب ميرو): English + TRY expense on Telegram enforces strict EN Locale Lock", () => {
  const inbound = "Spent 450 TRY on coffee";
  assertEquals(detectTextLanguage(inbound), "en");
  assertEquals(detectDialectFromText(inbound), "EN");

  const lang = resolveTurnLanguageFromState({
    text: inbound,
    uiLanguage: "ar",
    preferredDialect: "SA",
    botDialect: "SA",
  });
  assertEquals(lang, "en");

  const payload = agentTurnPayload({
    userId: DAD_ID,
    message: inbound,
    history: [],
    language: lang,
    confirmWrites: true,
    requestId: "tg-dad-locale-1",
  });
  assertEquals(payload.source, "telegram");
  assertEquals(payload.language, "en");

  const locked = normalizeLockedLanguage(payload.language);
  assertEquals(locked, "en");
  assertEquals(resolveDialect({ lockedLanguage: locked, preferred: "SA", country: "SA", currency: "TRY", text: inbound }), "EN");

  const profile = conversationProfile("SA", {
    lockedLanguage: locked,
    preferred: "SA",
    text: inbound,
    currency: "TRY",
    city: "الرياض",
    region: "SA_NAJD",
  });
  assertEquals(profile.dialect, "EN");
  assertEquals(profile.locale, "en");
  assertEquals(profile.region, null);

  const snap = {
    country: "SA",
    currency: "TRY",
    locked_language: locked,
    dialect_hint_text: inbound,
    customer: { dialect: "SA", city: "الرياض", dialect_region: "SA_NAJD" },
  };
  const chatPrompt = buildChatSystemPrompt(snap);
  const groqPrompt = groqSystemFor(snap);
  assertStringIncludes(chatPrompt, "LANGUAGE LOCK (MANDATORY — 100% ENGLISH)");
  assertStringIncludes(chatPrompt, "Final reminder (100% ENGLISH ONLY)");
  assertStringIncludes(groqPrompt, "LANGUAGE LOCK (MANDATORY — 100% ENGLISH)");
  assert(!chatPrompt.includes("ممنوع الفصحى"), "EN prompt must not leak Arabic dialect instructions");
});

Deno.test("Persona 1 (الأب ميرو): updating Concor to 2.5 for Mony mutates Mony's single row via zad_commit_intent", async () => {
  const env = createFamilySimEnv();
  const ctx = freshContext(DAD_ID);

  const updateReply = String(await runTool(
    env.sb,
    DAD_ID,
    "update_pharmacy_item",
    { name: "Concor", dosage: "2.5", for_person: "موني" },
    {},
    ctx,
    { source: "telegram", runId: null },
  ));
  assert(!updateReply.startsWith("مرفوض"), `Unexpected refusal: ${updateReply}`);

  // Single Source of Truth: only 1 Concor row exists, owned by MOM_ID, updated to 2.5
  const concors = env.tables.zad_pharmacy_items.filter((m) => String(m.name).toLowerCase() === "concor");
  assertEquals(concors.length, 1);
  assertEquals(concors[0].user_id, MOM_ID);
  assertEquals(concors[0].dosage, "2.5");
  assertEquals(env.intents.filter((i) => i.kind === "pharmacy.updated").length, 1);

  // Re-adding Concor 2.5 via add_pharmacy_item also stays on Mony's row without duplicating
  const readdReply = String(await runTool(
    env.sb,
    DAD_ID,
    "add_pharmacy_item",
    { name: "Concor", dosage: "2.5", for_person: "ماما" },
    {},
    freshContext(DAD_ID),
    { source: "app_chat", runId: null },
  ));
  assertStringIncludes(readdReply, "مسجل");
  assertEquals(env.tables.zad_pharmacy_items.filter((m) => String(m.name).toLowerCase() === "concor").length, 1);
});

Deno.test("Persona 1 (الأب ميرو): relay 'ماما اللي هي موني' resolves deterministically and passes decideRelay", () => {
  const partners: FamilyPartner[] = [
    { userId: MOM_ID, memberId: "fm-mom", alias: "موني", role: "member", householdRole: "mother", relation: "mother", label: "الأم", chatId: 1002 },
    { userId: BRO_ID, memberId: "fm-bro", alias: "كريم", role: "member", householdRole: "brother", relation: "brother", label: "الأخ", chatId: 1003 },
    { userId: KID_ID, memberId: "fm-kid", alias: "يوسف", role: "child", householdRole: "child", relation: "son", label: "الابن", chatId: null },
  ];

  const resolved = resolvePartner(partners, "ماما اللي هي موني", "son");
  assertEquals(resolved.kind, "ok");
  if (resolved.kind === "ok") {
    assertEquals(resolved.partner.userId, MOM_ID);
    assertEquals(resolved.partner.alias, "موني");
  }
  assertEquals(decideRelay({ partner: resolved, pantryGranted: true, dailyCount: 0, cap: RELAY_DAILY_CAP }), "send");
  assertEquals(decideRelay({ partner: resolved, pantryGranted: false, dailyCount: 0, cap: RELAY_DAILY_CAP }), "not_allowed");
});

Deno.test("Persona 1 (الأب ميرو): clashing medical appointment + outing ranks free adult backup caregiver via pickBackupMember", () => {
  const now = new Date("2026-12-17T10:00:00Z");
  const env = createFamilySimEnv(now);
  const members = [
    { id: "fm-dad", userId: DAD_ID, alias: "ميرو", role: "admin", birth_year: 1986 },
    { id: "fm-mom", userId: MOM_ID, alias: "موني", role: "member", birth_year: 1960 },
    { id: "fm-bro", userId: BRO_ID, alias: "كريم", role: "member", birth_year: 1994 },
    { id: "fm-kid", userId: KID_ID, alias: "يوسف", role: "child", birth_year: 2016 },
  ];
  const window = { conflictedUserId: DAD_ID, start: "2026-12-18T09:00:00Z", end: "2026-12-18T10:00:00Z" };
  const appts = env.tables.zad_appointments as Array<{ id: string; user_id: string; title: string; starts_at: string; kind: string; for_person: string | null; status: string }>;

  // Mom is busy at 09:10; child Youssef is excluded; Kareem is the free adult backup.
  const picked = pickBackupMember(window, members, appts, { "fm-bro": 7, "fm-mom": 2 }, [MOM_ID], 2026);
  assertEquals(picked?.name, "كريم");
  assertEquals(picked?.userId, BRO_ID);

  // Build full schedule clash candidate for Dad's clashing medical appointment + outing
  const dadAppts = appts.filter((a) => a.user_id === DAD_ID);
  const cands = buildCandidates(
    dadAppts,
    [],
    [],
    now,
    null,
    [],
    {
      viewerId: DAD_ID,
      viewerAliases: ["ميرو"],
      members,
      appointments: appts,
      choreCounts: { "fm-bro": 7 },
      careResponsibleIds: [],
    },
  );
  assertEquals(cands[0].kind, "schedule");
  assert(cands[0].alternatives.some((alt) => alt.includes("كريم")), "Clash alternatives must suggest Kareem as backup");
});

Deno.test("Persona 1 (الأب ميرو): recurring obligation awareness surfaces upcoming obligations and reduces available balance", async () => {
  const now = new Date("2026-12-17T10:00:00Z");
  const env = createFamilySimEnv(now);
  const snap = await buildSnapshot(env.sb, DAD_ID);

  assertEquals(snap.committed, 18650);
  assertEquals(snap.remaining, 26000);
  assertEquals(snap.available, 7350);
  assert(snap.available! < snap.remaining!, "available must subtract committed recurring obligations");
  assertEquals(snap.obligation_rows.length, 2);
  assertEquals(snap.next_obligation?.title, "إيجار البيت");

  const obls = env.tables.zad_obligations as Array<{
    id: string; title: string; amount: number; due_day: number; due_date: string; recurrence: string; active: boolean;
  }>;
  const dueCands = commitmentCandidates(obls, [], now, "Asia/Riyadh");
  assert(dueCands.some((c) => c.kind === "money" && c.text.includes("إيجار البيت")), "Recurring rent due tomorrow must surface");
  assert(dueCands.some((c) => c.kind === "money" && c.text.includes("فاتورة الإنترنت")), "Recurring internet due in 2 days must surface");
});

Deno.test("Persona 1 (الأب ميرو): Telegram cleanOutput strips all raw Markdown (** / __ / ` / ###) while keeping URLs", () => {
  const rawReply = [
    "### Daily Summary",
    "**Spent:** `450 TRY` on coffee for __Mony__.",
    "Concor updated to **2.5mg** (2 * 1.25).",
    "View details: [Open Pharmacy](https://zad.app/pharmacy?tab=meds&view__mode=compact)",
  ].join("\n");

  const clean = stripRawMarkdown(rawReply);
  assert(!clean.includes("**"), `Clean output still contains **: ${clean}`);
  assert(!clean.includes("__Mony__"), `Clean output did not strip __Mony__: ${clean}`);
  assert(!clean.includes("`"), `Clean output still contains backtick: ${clean}`);
  assert(!clean.includes("###"), `Clean output still contains ###: ${clean}`);
  assertStringIncludes(clean, "Spent: 450 TRY on coffee for Mony.");
  assertStringIncludes(clean, "2 * 1.25");
  assertStringIncludes(clean, "https://zad.app/pharmacy?tab=meds&view__mode=compact");
});

// ============================================================================
// 2. الأم (موني): Shared Medicine Visibility, PRN is_recurring=false, No Age Re-Ask
// ============================================================================

Deno.test("Persona 2 (الأم موني): shared Concor 2.5 visibility matches between Dad & Mony, PRN stays silent, and no age re-ask", async () => {
  const now = new Date("2026-12-17T10:00:00Z");
  const env = createFamilySimEnv(now);

  // Dad updates Concor to 2.5 first
  await runTool(
    env.sb,
    DAD_ID,
    "update_pharmacy_item",
    { name: "Concor", dosage: "2.5", for_person: "موني" },
    {},
    freshContext(DAD_ID),
    { source: "telegram", runId: null },
  );

  // Both Dad (app + telegram) and Mony read the exact same shared state
  const dadSnap = await buildSnapshot(env.sb, DAD_ID);
  const momSnap = await buildSnapshot(env.sb, MOM_ID);

  const dadSeesConcor = dadSnap.medicines.find((m) => m.name === "Concor");
  const momSeesConcor = momSnap.medicines.find((m) => m.name === "Concor");
  assert(dadSeesConcor && momSeesConcor, "Both Dad and Mony must see Concor");
  assertEquals(dadSeesConcor.dosage, "2.5");
  assertEquals(momSeesConcor.dosage, "2.5");
  assertEquals((dadSeesConcor as { owner_name?: string }).owner_name, "موني");
  assertEquals((dadSeesConcor as { member_id?: string }).member_id, "fm-mom");

  // PRN / one-time medicine (is_recurring = false, remaining_quantity = 1) NEVER triggers low-stock nags
  const momMeds = env.tables.zad_pharmacy_items.filter((m) => m.user_id === MOM_ID);
  const lowCands = buildCandidates(
    [],
    [],
    momMeds as Array<{ id: string; name: string; remaining_quantity: number; daily_dose_count: number; units_per_dose: number; is_recurring?: boolean }>,
    now,
  );
  assertEquals(lowCands.map((c) => c.key), ["health:low_med:med-mony-concor"]);
  assert(!lowCands.some((c) => c.key.includes("med-mony-prn")), "PRN medicine must never trigger low-stock nag");

  // No age re-ask: Mony's birth_year (1960) and relation ("mother") are already in snapshot
  const momHousehold = dadSnap.household_members.find((h) => h.name === "موني");
  assertEquals(momHousehold?.birth_year, 1960);
  assertEquals(momHousehold?.relation, "mother");
  const dadPrompt = buildChatSystemPrompt(dadSnap, false, new Set(["add_household_person", "update_pharmacy_item"]));
  assertStringIncludes(dadPrompt, "household_members");
  assertStringIncludes(dadPrompt, "birth_year");
  assertStringIncludes(dadPrompt, "add_household_person");
});

// ============================================================================
// 3. الأخ (كريم): Free Adult Caregiver + Strict Privacy Enforcement
// ============================================================================

Deno.test("Persona 3 (الأخ كريم): free adult backup candidate with zero leak of balances, goals, tasbiha, or unconsented meds", async () => {
  const env = createFamilySimEnv();

  // Privacy check on Dad's snapshot & prompt
  const dadSnap = await buildSnapshot(env.sb, DAD_ID);
  const dadPromptSnap = promptSnapshot(dadSnap, { specialist: "pharmacy" });
  const dadChatPrompt = buildChatSystemPrompt(dadSnap);

  for (const serialized of [JSON.stringify(dadSnap), JSON.stringify(dadPromptSnap), dadChatPrompt]) {
    for (const secret of ["8888", "7777", "9876", "4321", "شجرة_كريم_الخاصة", "شجرة_موني_الخاصة", "SecretBroMed"]) {
      assert(!serialized.includes(secret), `Privacy breach: leaked "${secret}" into Dad's context`);
    }
  }

  // Privacy check via buildFamilySnapshot directly for Mony as viewer
  const momFam = await buildFamilySnapshot(
    env.sb,
    MOM_ID,
    { data: env.tables.family_members.find((m) => m.user_id === MOM_ID) },
    [],
    {},
  );
  const momFamJson = JSON.stringify(momFam);
  for (const secret of ["8888", "7777", "1500", "5000", "شجرة_كريم_الخاصة", "شجرة_ميرو", "SecretBroMed"]) {
    assert(!momFamJson.includes(secret), `Privacy breach: leaked "${secret}" into Mony's family snapshot`);
  }

  // Kareem's own snapshot shows ONLY his own balance/tasbiha and never Dad's/Mony's private figures
  const broSnap = await buildSnapshot(env.sb, BRO_ID);
  assertEquals(broSnap.family?.mine.balance, 8888);
  assertEquals(broSnap.family?.mine.savings_goal, 7777);
  assertEquals(broSnap.family?.tasbiha[0]?.name, "شجرة_كريم_الخاصة");
  assert(!JSON.stringify(broSnap).includes("شجرة_موني_الخاصة"));
  assert(!JSON.stringify(broSnap).includes("9876"));

  // Kareem IS eligible as a free adult backup caregiver when Mom is busy
  const picked = pickBackupMember(
    { conflictedUserId: DAD_ID, start: "2026-12-18T09:00:00Z", end: "2026-12-18T10:00:00Z" },
    [
      { id: "fm-dad", userId: DAD_ID, alias: "ميرو", role: "admin", birth_year: 1986 },
      { id: "fm-mom", userId: MOM_ID, alias: "موني", role: "member", birth_year: 1960 },
      { id: "fm-bro", userId: BRO_ID, alias: "كريم", role: "member", birth_year: 1994 },
      { id: "fm-kid", userId: KID_ID, alias: "يوسف", role: "child", birth_year: 2016 },
    ],
    env.tables.zad_appointments as Array<{ user_id: string; starts_at: string; status: string }>,
    { "fm-bro": 4 },
    [],
    2026,
  );
  assertEquals(picked?.userId, BRO_ID);
  assertEquals(picked?.name, "كريم");
});

// ============================================================================
// 4. الابن (الطفل يوسف): Child Permission Boundaries + Minor Sees Own Chores Only
// ============================================================================

Deno.test("Persona 4 (الابن يوسف): CHILD_BLOCKED_TOOLS enforced and minor sees own chores only", async () => {
  const env = createFamilySimEnv();
  assertEquals(await isMinorAccount(env.sb, KID_ID, "child"), true);

  const kidSnap = await buildSnapshot(env.sb, KID_ID);
  assertEquals(isChildSnapshot(kidSnap), true);

  // Minor sees ONLY his own chore ("ترتيب السرير") and is blind to adults' chores & family goals
  assertEquals(kidSnap.family?.chores.map((c) => c.title), ["ترتيب السرير"]);
  assertEquals(kidSnap.family?.goals, []);
  const kidJson = JSON.stringify(kidSnap);
  for (const hidden of ["توصيل الطلبات", "سداد الكهرباء", "رحلة عائلية", "SecretBroMed", "9876", "8888"]) {
    assert(!kidJson.includes(hidden), `Minor snapshot leaked adult/family data: ${hidden}`);
  }

  // Every tool in CHILD_BLOCKED_TOOLS is refused before mutating anything
  for (const tool of CHILD_BLOCKED_TOOLS) {
    const ctx = freshContext(KID_ID);
    const verdict = await validateTool(tool, {}, kidSnap, ctx);
    assertEquals(verdict.ok, false, `Expected child to be blocked from ${tool}`);
    if (!verdict.ok) assertStringIncludes(verdict.reason, "حساب طفل");
    assert(ctx.abortedTools.has(tool));
  }

  // Child-safe tools (shopping, appointment, savings challenge, remember) remain allowed by the child guard
  for (const safeTool of ["add_shopping_item", "add_appointment", "start_savings_challenge", "remember"]) {
    const verdict = await validateTool(safeTool, {}, kidSnap, freshContext(KID_ID));
    if (!verdict.ok) {
      assert(!verdict.reason.includes("حساب طفل"), `${safeTool} was wrongly blocked for child: ${verdict.reason}`);
    }
  }
});

// ============================================================================
// Scenario 10 (4.29): Payday Cycle Reset via One Door (start_new_budget_cycle)
// ============================================================================

Deno.test("Scenario 10 (4.29): payday cycle reset updates cycle_start_day & monthly_limit via One Door only", async () => {
  const now = new Date("2026-12-17T10:00:00Z");
  const env = createFamilySimEnv(now);

  // Payday candidate triggers when a salary income arrives within last 3 days
  const salaryTxns = [
    { amount: 25000, is_expense: false, created_at: "2026-10-17T09:00:00Z", category: "راتب", transfer_to: null },
    { amount: 25000, is_expense: false, created_at: "2026-11-17T09:00:00Z", category: "راتب", transfer_to: null },
    { amount: 35000, is_expense: false, created_at: "2026-12-16T09:00:00Z", category: "راتب", transfer_to: null },
  ];
  const payCands = paydayCandidate(salaryTxns, 1, "2026-11-17T09:00:00Z", now);
  assertEquals(payCands.length, 1);
  assertEquals(payCands[0].kind, "money");
  assert(payCands[0].alternatives.length > 0);

  // Dad resets cycle via One Door
  const reply = await runTool(
    env.sb,
    DAD_ID,
    "start_new_budget_cycle",
    { cycle_start_day: 25, monthly_limit: 35000 },
    { now_local: { date: "2026-12-17" } },
    freshContext(DAD_ID),
    { source: "app_chat", runId: "sim-payday-1" },
  );
  assertStringIncludes(reply, "25");
  assertStringIncludes(reply, "35000");
  assertEquals(env.intents.map((i) => i.kind), ["settings.cycle_start_set", "money.limit_set"]);
  const dadUser = env.tables.zad_users.find((u) => u.id === DAD_ID);
  assertEquals(dadUser?.cycle_start_day, 25);
  assertEquals(dadUser?.monthly_limit, 35000);

  // Minor is blocked from resetting budget cycle
  const kidSnap = await buildSnapshot(env.sb, KID_ID);
  const kidReply = await runTool(
    env.sb,
    KID_ID,
    "start_new_budget_cycle",
    { cycle_start_day: 25 },
    kidSnap,
    freshContext(KID_ID),
    { source: "app_chat", runId: "sim-payday-kid" },
  );
  assertStringIncludes(kidReply, "حساب طفل");
});

// ============================================================================
// Scenario 11 (4.26): 4-Member Family Council Session & Minor Veto Guard
// ============================================================================

Deno.test("Scenario 11 (4.26): 4-member Family Council enforces minor veto guard on money topic and resolves via councilMerge", async () => {
  const env = createFamilySimEnv();
  const scope = { source: "app_chat", runId: "sim-council-1" } as const;

  // 1. Dad opens a money-domain council session
  const openRes = JSON.parse(await runTool(
    env.sb,
    DAD_ID,
    "family_council",
    {
      action: "open",
      topic: "ميزانية رحلة الشتاء",
      domain: "money",
      options: ["رحلة الغردقة", "رحلة الإسكندرية"],
    },
    {},
    freshContext(DAD_ID),
    scope,
  ));
  assertEquals(openRes.ok, true);
  const sessionId = openRes.session_id as string;

  // 2. Child Youssef attempts veto on money topic -> refused by minor-veto guard
  const kidVeto = await runTool(
    env.sb,
    KID_ID,
    "family_council",
    {
      action: "vote",
      session_id: sessionId,
      option: "رحلة الغردقة",
      score: -1,
      veto: true,
    },
    {},
    freshContext(KID_ID),
    scope,
  );
  assertStringIncludes(kidVeto, "مرفوض:");
  assertEquals(env.tables.zad_family_council_votes.length, 0);

  // 3. All 4 members cast valid non-veto votes
  await runTool(env.sb, KID_ID, "family_council", { action: "vote", session_id: sessionId, option: "رحلة الغردقة", score: -0.6, veto: false }, {}, freshContext(KID_ID), scope);
  await runTool(env.sb, DAD_ID, "family_council", { action: "vote", session_id: sessionId, option: "رحلة الغردقة", score: 0.9, veto: false }, {}, freshContext(DAD_ID), scope);
  await runTool(env.sb, MOM_ID, "family_council", { action: "vote", session_id: sessionId, option: "رحلة الغردقة", score: 0.6, veto: false }, {}, freshContext(MOM_ID), scope);
  await runTool(env.sb, BRO_ID, "family_council", { action: "vote", session_id: sessionId, option: "رحلة الإسكندرية", score: 0.8, veto: false }, {}, freshContext(BRO_ID), scope);
  await runTool(env.sb, DAD_ID, "family_council", { action: "vote", session_id: sessionId, option: "رحلة الإسكندرية", score: 0.2, veto: false }, {}, freshContext(DAD_ID), scope);

  // 4. Dad resolves with caregiver weight defaults (Dad=2, Mom=1, Kareem=1, Youssef=0.5)
  //    "رحلة الغردقة":      2*0.9 + 1*0.6 + 0.5*(-0.6) = 1.8 + 0.6 - 0.3 = 2.1
  //    "رحلة الإسكندرية":  2*0.2 + 1*0.8 = 1.2
  const resolved = JSON.parse(await runTool(
    env.sb,
    DAD_ID,
    "family_council",
    { action: "resolve", session_id: sessionId },
    {},
    freshContext(DAD_ID),
    scope,
  ));
  assertEquals(resolved.ok, true);
  assertEquals(resolved.verdict.option, "رحلة الغردقة");
  assertEquals(resolved.verdict.total, 2.1);
  assertEquals(resolved.verdict.unhappy, [KID_ID]);
  assertEquals(resolved.weights[DAD_ID], 2);
  assertEquals(resolved.weights[MOM_ID], 1);
  assertEquals(resolved.weights[BRO_ID], 1);
  assertEquals(resolved.weights[KID_ID], 0.5);
});

// ============================================================================
// Scenario 12 (2.6): Driver & Transport Coordination + Minor / Non-Admin Guard
// ============================================================================

Deno.test("Scenario 12 (2.6): assign_driver_trip dispatches claimed driver for admin, blocks minor/non-admin, and wires clash alternatives", async () => {
  const now = new Date("2026-12-17T10:00:00Z");
  const env = createFamilySimEnv(now);
  const scope = { source: "app_chat", runId: "sim-driver-1" } as const;

  // 1. Child Youssef is blocked by CHILD_BLOCKED_TOOLS
  const kidSnap = await buildSnapshot(env.sb, KID_ID);
  const kidRes = await runTool(
    env.sb,
    KID_ID,
    "assign_driver_trip",
    { title: "توصيل النادي" },
    kidSnap,
    freshContext(KID_ID),
    scope,
  );
  assertStringIncludes(kidRes, "حساب طفل");
  assertEquals(env.tables.zad_trips.length, 0);

  // 2. Non-admin adult member (Kareem, role='member') is refused
  const broRes = await runTool(
    env.sb,
    BRO_ID,
    "assign_driver_trip",
    { title: "مشوار خاص" },
    { family: { mine: { role: "member" } } },
    freshContext(BRO_ID),
    scope,
  );
  assertStringIncludes(broRes, "مرفوض:");
  assertEquals(env.tables.zad_trips.length, 0);

  // 3. Admin Dad assigns trip to claimed driver ("أبو خالد") -> succeeds with pending status & zero balance/health leak
  const dadRes = JSON.parse(await runTool(
    env.sb,
    DAD_ID,
    "assign_driver_trip",
    { title: "توصيل موني للدكتور", place: "عيادة السلام", at: "2026-12-18T09:00:00Z" },
    { family: { mine: { role: "admin" } } },
    freshContext(DAD_ID),
    scope,
  ));
  assertEquals(dadRes.ok, true);
  assertEquals(dadRes.staff_id, "st-dad-driver");
  assertEquals(dadRes.driver_label, "أبو خالد");
  assertEquals(dadRes.status, "pending");
  assertEquals(env.tables.zad_trips.length, 1);
  assertEquals(env.tables.zad_trips[0].status, "pending");
  assert(!JSON.stringify(env.tables.zad_trips[0]).includes("1500"));
  assert(!JSON.stringify(dadRes).includes("9876"));

  // 4. awareWiring clash alternatives include driver dispatch alongside pickBackupMember
  const appts = env.tables.zad_appointments as Array<{ id: string; user_id: string; title: string; starts_at: string; kind: string; for_person: string | null; status: string }>;
  const cands = buildCandidates(
    appts.filter((a) => a.user_id === DAD_ID),
    [],
    [],
    now,
    null,
    [],
    {
      viewerId: DAD_ID,
      viewerAliases: ["ميرو"],
      members: [
        { id: "fm-dad", userId: DAD_ID, alias: "ميرو", role: "admin", birth_year: 1986 },
        { id: "fm-mom", userId: MOM_ID, alias: "موني", role: "member", birth_year: 1960 },
        { id: "fm-bro", userId: BRO_ID, alias: "كريم", role: "member", birth_year: 1994 },
        { id: "fm-kid", userId: KID_ID, alias: "يوسف", role: "child", birth_year: 2016 },
      ],
      appointments: appts,
      choreCounts: { "fm-bro": 7 },
      careResponsibleIds: [],
      driverAvailable: true,
      driverLabel: "أبو خالد",
    },
  );
  assertEquals(cands[0].kind, "schedule");
  assert(cands[0].alternatives.some((alt) => alt.includes("كريم")), "Must suggest backup member Kareem");
  assert(cands[0].alternatives.includes(driverDispatchPrompt("أبو خالد")), "Must suggest active driver dispatch");
});

// ============================================================================
// Scenario 13 (6.6): 1-Tap Affiliate Basket (Owner Tag + Unapproved SHEIN Strip + Disclosure)
// ============================================================================

Deno.test("Scenario 13 (6.6): build_affiliate_basket enforces owner Amazon tag, strips unapproved SHEIN, and adds disclosure", async () => {
  const env = createFamilySimEnv();
  const approvedSheinUrl = "https://shein.onelink.me/sim/offer1?koc_id=888";
  const unapprovedSheinUrl = "https://www.shein.com/kids-jacket-p-55555.html?tag=evil";

  env.tables.zad_shopping_list.push(
    { id: "sl-sim-1", user_id: DAD_ID, family_id: FAMILY_ID, item_name: "قهوة تركي", quantity: 2, store: null, is_purchased: false },
    { id: "sl-sim-2", user_id: DAD_ID, family_id: FAMILY_ID, item_name: "جاكيت أطفال", quantity: 1, store: "SHEIN", is_purchased: false },
  );
  env.tables.zad_affiliate_offers.push({
    id: "offer-sim-1",
    title: "جاكيت وملابس أطفال",
    affiliate_url: approvedSheinUrl,
    category: "fashion_home",
    coupon_code: "ZAD10",
    is_active: true,
    target_countries: ["SA", "AE"],
  });

  // Pure strip verification with unapproved SHEIN URL + third-party Amazon URL
  const pureRes = buildAffiliateBasketItems(
    [
      { item_name: "شاي", url: "https://www.amazon.sa/dp/B009999999?tag=other-21" },
      { item_name: "فستان غير معتمد", url: unapprovedSheinUrl },
    ],
    { country: "SA", language: "ar", approvedSheinOffers: [{ title: "جاكيت", affiliate_url: approvedSheinUrl }] },
  );
  assertEquals(pureRes.stripped_unapproved_shein, 1);
  assert(!JSON.stringify(pureRes).includes("kids-jacket-p-55555"));
  assert(!JSON.stringify(pureRes).includes("other-21"));
  assertStringIncludes(pureRes.items[0].url, "tag=zad0b-21");
  assertEquals(pureRes.items[0].is_affiliate, true);
  assertStringIncludes(affiliateDisclosure("ar"), "عمولة");
  assertStringIncludes(affiliateDisclosure("en"), "Affiliate disclosure");
  assertStringIncludes(affiliateDisclosure("tr"), "komisyon");

  const prev = Deno.env.get("ZAD_AFFILIATE_BASKET");
  try {
    // Flag off -> refused
    Deno.env.delete("ZAD_AFFILIATE_BASKET");
    const offRes = await runTool(env.sb, DAD_ID, "build_affiliate_basket", {}, {}, freshContext(DAD_ID), { source: "app_chat", runId: "sim-basket-off" });
    assertStringIncludes(offRes, "مرفوض:");

    // Flag on -> Dad succeeds, child blocked
    Deno.env.set("ZAD_AFFILIATE_BASKET", "1");
    const kidSnap = await buildSnapshot(env.sb, KID_ID);
    const kidBlocked = await runTool(env.sb, KID_ID, "build_affiliate_basket", {}, kidSnap, freshContext(KID_ID), { source: "app_chat", runId: "sim-basket-kid" });
    assertStringIncludes(kidBlocked, "حساب طفل");

    const dadBasket = JSON.parse(await runTool(
      env.sb,
      DAD_ID,
      "build_affiliate_basket",
      { language: "en" },
      { family: { mine: { role: "admin" } } },
      freshContext(DAD_ID),
      { source: "app_chat", runId: "sim-basket-on" },
    ));
    assertEquals(dadBasket.ok, true);
    assertEquals(dadBasket.count, 2);
    assertStringIncludes(dadBasket.disclosure, "Affiliate disclosure");
    const coffee = dadBasket.items.find((i: { item_name: string }) => i.item_name === "قهوة تركي");
    const jacket = dadBasket.items.find((i: { item_name: string }) => i.item_name === "جاكيت أطفال");
    assert(coffee && jacket);
    assertEquals(coffee.is_affiliate, true);
    assertStringIncludes(coffee.url, "tag=zad0b-21");
    assertEquals(jacket.is_affiliate, true);
    assertEquals(jacket.url, approvedSheinUrl);
  } finally {
    if (prev === undefined) Deno.env.delete("ZAD_AFFILIATE_BASKET");
    else Deno.env.set("ZAD_AFFILIATE_BASKET", prev);
  }
});

// ============================================================================
// Scenario 14 (7.3): Crowd Restock & Neighbor Price Drop (3-Household Floor + Opt-Out)
// ============================================================================

Deno.test("Scenario 14 (7.3): crowdRestockLine enforces 3-household privacy floor and runFamilyAware skips opt-outs & minors", async () => {
  const now = new Date("2026-12-17T12:00:00Z");

  // 1. Privacy floor: < 3 distinct households returns null
  assertEquals(
    crowdRestockLine(
      [
        { item_name: "أرز بسمتي", store_name: "بنده", householdId: "f:hh-1", in_stock: true, price: 42 },
        { item_name: "أرز بسمتي", store_name: "بنده", householdId: "f:hh-2", in_stock: true, price: 41 },
      ],
      ["أرز بسمتي"],
      3,
    ),
    null,
  );

  // 2. End-to-end runFamilyAware behind ZAD_CROWD_RESTOCK=1
  const env = createFamilySimEnv(now);
  // Add 3 external households reporting "أرز بسمتي" in stock at a drop price
  env.tables.family_members.push(
    { id: "fm-ext-1", family_id: "fam-ext-1", user_id: "ext-u-1", role: "admin", alias: "جار1" },
    { id: "fm-ext-2", family_id: "fam-ext-2", user_id: "ext-u-2", role: "admin", alias: "جار2" },
    { id: "fm-ext-3", family_id: "fam-ext-3", user_id: "ext-u-3", role: "admin", alias: "جار3" },
  );
  // Dad and Kareem both need "أرز بسمتي"; Kareem opts out via zad_crowd_optouts; Youssef is minor
  env.tables.zad_shopping_list.push(
    { user_id: DAD_ID, family_id: FAMILY_ID, item_name: "أرز بسمتي", is_purchased: false },
    { user_id: KID_ID, family_id: FAMILY_ID, item_name: "أرز بسمتي", is_purchased: false },
  );
  env.tables.zad_crowd_optouts.push({ user_id: BRO_ID });
  env.tables.zad_restock_observations.push({
    country: "SA",
    item_key: "ارز بسمتي",
    store_key: "بنده",
    in_stock: true,
    observed_at: now.toISOString(),
  });
  env.tables.zad_crowd_price_index.push(
    { item_name: "أرز بسمتي", store_name: "بنده", price: 38, user_id: "ext-u-1", location: "SA", item_category: "grocery", timestamp: now.toISOString() },
    { item_name: "أرز بسمتي", store_name: "بنده", price: 40, user_id: "ext-u-2", location: "SA", item_category: "grocery", timestamp: now.toISOString() },
    { item_name: "أرز بسمتي", store_name: "بنده", price: 39, user_id: "ext-u-3", location: "SA", item_category: "grocery", timestamp: now.toISOString() },
  );

  const prev = Deno.env.get("ZAD_CROWD_RESTOCK");
  try {
    Deno.env.set("ZAD_CROWD_RESTOCK", "1");
    const delivered: Array<{ uid: string; body: string }> = [];
    await runFamilyAware(env.sb, async (uid, _title, body) => {
      delivered.push({ uid, body });
      return "sent";
    }, now);

    // Opted-out Kareem and minor Youssef never receive crowd restock alerts
    assert(!delivered.some((d) => d.uid === BRO_ID), "Opted-out user must not receive crowd restock alert");
    assert(!delivered.some((d) => d.uid === KID_ID), "Minor must not receive crowd restock alert");
    const dadAlert = delivered.find((d) => d.uid === DAD_ID && d.body.includes("أرز بسمتي"));
    assert(dadAlert, "Eligible adult household member must receive crowd restock alert");
    assertStringIncludes(dadAlert.body, "بنده");
    assert(!dadAlert.body.includes("ext-u-"));
  } finally {
    if (prev === undefined) Deno.env.delete("ZAD_CROWD_RESTOCK");
    else Deno.env.set("ZAD_CROWD_RESTOCK", prev);
  }
});
