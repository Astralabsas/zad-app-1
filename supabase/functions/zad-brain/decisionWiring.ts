// 4.1 + 4.3 + 4.5 + 4.19: Backend wiring for Decision Card, Option Impact,
// City Context, and Nightly Acceptance/Correction Metric Summary.
// ALL feature flags default OFF and are enabled ONLY when env === "1".
// Privacy-safe: zero PII, raw tokens, coordinates, or health values in logs or keys.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { acceptRate, type KindStats } from "../_shared/acceptRate.ts";
import type { Candidate, Pick as AwarePick } from "../_shared/awarePick.ts";
import { type CityState, cityContext, normalizeCity, type Place } from "../_shared/cityContext.ts";
import { HOLY_CITIES, tripPurpose } from "./tripPurpose.ts";
import { tripPurposeLine } from "./tripPurposeLine.ts";
import { type Card, decisionCard } from "../_shared/decisionCard.ts";
import { optionImpact, type Option, type Rated } from "../_shared/optionImpact.ts";
import type { FamilyEvent, Plan } from "../_shared/priorityPlan.ts";
import { toEvents } from "./acceptMetrics.ts";
import { decisionColumns } from "./decisionColumns.ts";
import { travelContext } from "./shared.ts";

export const DECISION_CARD_FLAG = "ZAD_DECISION_CARD";
export const OPTION_IMPACT_FLAG = "ZAD_OPTION_IMPACT";
export const CITY_CONTEXT_FLAG = "ZAD_CITY_CONTEXT";

export type EnvGetter = (k: string) => string | undefined;
const defaultEnv: EnvGetter = (k) => Deno.env.get(k);

export const decisionCardEnabled = (get: EnvGetter = defaultEnv): boolean =>
  get(DECISION_CARD_FLAG) === "1";

export const optionImpactEnabled = (get: EnvGetter = defaultEnv): boolean =>
  get(OPTION_IMPACT_FLAG) === "1";

export const cityContextEnabled = (get: EnvGetter = defaultEnv): boolean =>
  get(CITY_CONTEXT_FLAG) === "1";

// ── 4.1 Decision Card Wiring ───────────────────────────────────────────────────

export interface DecisionAwareResult {
  key: string;
  text: string;
  card: Card | null;
  columns: ReturnType<typeof decisionColumns>;
}

/**
 * Formats an `awarePick` selection as a Decision Card when `ZAD_DECISION_CARD === "1"`.
 * When the flag is OFF, preserves the exact legacy single-line prompt `${pick.text} تحب نرتّبها؟`.
 */
export function applyDecisionCard(
  pick: NonNullable<AwarePick>,
  get: EnvGetter = defaultEnv,
): DecisionAwareResult {
  const columns = decisionColumns({
    reasons: pick.reasons,
    confidence: pick.confidence,
    alternatives: pick.alternatives,
  });
  const legacyText = `${pick.text} تحب نرتّبها؟`;

  if (!decisionCardEnabled(get)) {
    return { key: pick.key, text: legacyText, card: null, columns };
  }

  const card = decisionCard({
    suggestion: pick.text,
    reasons: pick.reasons,
    confidence: pick.confidence,
    alternatives: pick.alternatives,
  });
  if (!card.valid) {
    return { key: pick.key, text: legacyText, card: null, columns };
  }

  const body = [card.title, card.why, card.others].filter(Boolean).join("\n");
  return {
    key: pick.key,
    text: `${body}\nتحب نرتّبها؟`,
    card,
    columns,
  };
}

/** Returns optional `zad_insights` decision columns only when `ZAD_DECISION_CARD === "1"`. */
export function decisionInsightColumns(
  pick: AwarePick,
  get: EnvGetter = defaultEnv,
): ReturnType<typeof decisionColumns> {
  if (!pick || !decisionCardEnabled(get)) return {};
  return decisionColumns({
    reasons: pick.reasons,
    confidence: pick.confidence,
    alternatives: pick.alternatives,
  });
}

// ── 4.3 Option Impact Wiring ───────────────────────────────────────────────────

/**
 * Evaluates decision options with `optionImpact` when `ZAD_OPTION_IMPACT === "1"`.
 * Returns `[]` when the flag is OFF.
 */
export function rateOptionsIfEnabled(
  options: readonly Option[],
  budgetLeft: number,
  get: EnvGetter = defaultEnv,
): Rated[] {
  if (!optionImpactEnabled(get) || options.length === 0) return [];
  return optionImpact(options, budgetLeft);
}

/**
 * Enriches schedule clash alternatives with cost & time impact lines via `optionImpact`
 * when `ZAD_OPTION_IMPACT === "1"`. Preserves `existingAlternatives` unchanged when OFF.
 */
export function buildClashImpactAlternatives(
  input: {
    events: readonly FamilyEvent[];
    plan: Pick<Plan, "move">;
    budgetLeft?: number | null;
    existingAlternatives?: readonly string[];
  },
  get: EnvGetter = defaultEnv,
): string[] {
  const existing = [...(input.existingAlternatives ?? [])].filter((s) => s.trim() !== "");
  if (!optionImpactEnabled(get) || input.plan.move.length === 0) {
    return existing;
  }

  const byId = new Map(input.events.map((e) => [e.id, e]));
  const options: Option[] = [];
  for (const m of input.plan.move) {
    const ev = byId.get(m.id);
    if (!ev) continue;
    const startMs = Date.parse(ev.start);
    const endMs = Date.parse(ev.end);
    const minutesMoved = Number.isFinite(startMs) && Number.isFinite(endMs) && endMs > startMs
      ? Math.round((endMs - startMs) / 60_000)
      : 0;
    options.push({
      id: ev.id,
      label: ev.title,
      cost: 0,
      minutesMoved,
      peopleAffected: 1,
    });
  }

  if (options.length === 0) return existing;

  const budget = input.budgetLeft != null && Number.isFinite(input.budgetLeft)
    ? input.budgetLeft
    : Infinity;
  const rated = optionImpact(options, budget);
  const impactLines = rated.map((r) =>
    `تأجيل «${r.label}»: ${r.line}${r.best ? " (الأنسب)" : ""}`
  );

  const out: string[] = [];
  const seen = new Set<string>();
  for (const line of [...existing, ...impactLines]) {
    const key = line.trim();
    if (!key || seen.has(key)) continue;
    seen.add(key);
    out.push(key);
    if (out.length >= 3) break;
  }
  return out;
}

// ── 4.19 City Context Wiring ───────────────────────────────────────────────────

const CITY_CHANNEL_RE = /^(?:aware:)?city:(home|domestic_trip|abroad):/;

/** Extracts the most recent recorded city status from `zad_attention_sends` channel markers. */
export function previousCityStatusFromSends(
  sends: ReadonlyArray<{ channel: string; sent_at?: string }>,
): CityState["status"] | null {
  let bestStatus: CityState["status"] | null = null;
  let bestMs = -Infinity;
  for (const s of sends) {
    const m = CITY_CHANNEL_RE.exec(String(s.channel ?? ""));
    if (!m) continue;
    const ms = s.sent_at ? Date.parse(s.sent_at) : NaN;
    const score = Number.isFinite(ms) ? ms : 0;
    if (bestStatus === null || score >= bestMs) {
      bestStatus = m[1] as CityState["status"];
      bestMs = score;
    }
  }
  return bestStatus;
}

/** معرّف قصير ثابت للمدينة (هاش من الاسم المطبَّع، مش الاسم) لمفتاح السجل. مكة بكل أسمائها واحد. */
export function cityId(city: string): string {
  const k = normalizeCity(String(city ?? "").replace(/_/g, " "));
  const v = HOLY_CITIES[k] ?? k;
  if (!v) return "";
  let h = 5381;
  for (const ch of v) h = ((h * 33) ^ ch.codePointAt(0)!) >>> 0;
  return h.toString(36).slice(0, 7);
}

const CITY_KEY_RE = /^(?:aware:)?city:(home|domestic_trip|abroad):(\d{4}-\d{2}-\d{2})(?::([a-z0-9]+))?$/;

/** مدن الرحلة الحالية اللي اتقال لها سطر (بعد آخر رجوع للبيت)، وهل اتقال سطر مدينة النهاردة. */
export function tripCitiesFromSends(
  sends: ReadonlyArray<{ channel: string; sent_at?: string }>,
  day: string,
): { ids: Set<string>; sentToday: boolean } {
  const rows: { status: string; day: string; id: string; ms: number }[] = [];
  for (const s of sends) {
    const m = CITY_KEY_RE.exec(String(s.channel ?? ""));
    if (!m) continue;
    const ms = s.sent_at ? Date.parse(s.sent_at) : NaN;
    rows.push({ status: m[1], day: m[2], id: m[3] ?? "", ms: Number.isFinite(ms) ? ms : 0 });
  }
  rows.sort((a, b) => a.ms - b.ms);
  const ids = new Set<string>();
  let sentToday = false;
  for (const r of rows) {
    if (r.status === "home") { ids.clear(); sentToday = r.day === day; continue; }
    if (r.id) ids.add(r.id);
    if (r.day === day) sentToday = true;
  }
  return { ids, sentToday };
}

/**
 * Produces a privacy-safe `awarePick` travel candidate when city context changes
 * and `ZAD_CITY_CONTEXT === "1"`. Key uses only status + ISO date (no city name or PII).
 */
export function cityCandidate(
  input: {
    home: Place | null;
    nowPlace: Place | null;
    previous: CityState["status"] | null;
    now: Date;
    /** مدينة تانية في نفس الرحلة: سطر واحد بس لو السبب معروف (من غير سؤال تاني). */
    secondCity?: boolean;
  },
  get: EnvGetter = defaultEnv,
): Candidate | null {
  if (!cityContextEnabled(get)) return null;
  const state = cityContext(input.home, input.nowPlace, input.previous);
  if (input.secondCity) {
    if (state.status !== "domestic_trip" && state.status !== "abroad") return null;
  } else if (!state.changed || !state.line || state.status === "unknown") return null;

  // سبب السفر من المدينة والموسم. بره البلد، سطر شنطة الأدوية وفرق الوقت أهم من سطر الفسحة.
  const purpose = input.home && input.nowPlace
    ? tripPurpose(input.home, input.nowPlace, input.now, "Asia/Riyadh")
    : "unknown";
  const purposeLine = purpose === "leisure" && state.status === "abroad"
    ? null
    : tripPurposeLine(purpose, input.nowPlace?.city ?? "");
  if (input.secondCity && !purposeLine) return null;

  const day = input.now.toISOString().slice(0, 10);
  const cid = cityId(input.nowPlace?.city ?? "");
  const reasons = state.status === "abroad"
    ? ["انتقال لبلد مختلف عن بلد الإقامة"]
    : state.status === "domestic_trip"
    ? ["انتقال لمدينة مختلفة داخل البلد"]
    : ["رجوع لمدينة الإقامة"];
  const alternatives = state.status === "abroad"
    ? ["تجهيز شنطة الأدوية ومراجعة فرق التوقيت"]
    : state.status === "domestic_trip"
    ? ["ضبط مواعيد الصلاة والمشاوير على المدينة"]
    : [];

  return {
    key: `city:${state.status}:${day}${cid ? `:${cid}` : ""}`.slice(0, 55),
    kind: "travel",
    text: purposeLine ?? state.line ?? "",
    value: state.status === "abroad" ? 0.78 : 0.7,
    urgency: state.status === "abroad" ? 0.7 : 0.55,
    confidence: 0.85,
    reasons,
    alternatives,
  };
}

/**
 * Loads home (`zad_customer_profile.city` + `zad_users.country`) and current coarse city
 * (`zad_user_city`) when `ZAD_CITY_CONTEXT === "1"`, returning at most one candidate on state change.
 * Performs zero DB reads when the flag is OFF.
 */
export async function loadCityContextCandidate(
  sb: SupabaseClient,
  uid: string,
  sends: ReadonlyArray<{ channel: string; sent_at?: string }>,
  now: Date,
  userRow?: { country?: string | null; travel_country?: string | null; travel_since?: string | null } | null,
  get: EnvGetter = defaultEnv,
): Promise<Candidate | null> {
  if (!cityContextEnabled(get)) return null;
  try {
    const [{ data: profile }, { data: detected }] = await Promise.all([
      sb.from("zad_customer_profile").select("city").eq("user_id", uid).maybeSingle(),
      sb.from("zad_user_city").select("city,country").eq("user_id", uid).maybeSingle(),
    ]);

    const homeCountry = String(userRow?.country ?? "").trim().toUpperCase();
    const homeCity = String((profile as { city?: string | null } | null)?.city ?? "").trim();
    const home: Place | null = homeCity && homeCountry ? { city: homeCity, country: homeCountry } : null;

    const detectedCity = String((detected as { city?: string | null } | null)?.city ?? "").trim();
    const detectedCountry = String((detected as { country?: string | null } | null)?.country ?? "").trim().toUpperCase();

    const travel = travelContext(userRow, now.getTime());
    let nowPlace: Place | null = null;
    if (travel) {
      if (detectedCity && detectedCountry === travel.in) {
        nowPlace = { city: detectedCity, country: travel.in };
      }
    } else if (detectedCity) {
      const resolvedCountry = detectedCountry || homeCountry;
      if (resolvedCountry) {
        nowPlace = { city: detectedCity, country: resolvedCountry };
      }
    }

    const previous = previousCityStatusFromSends(sends) ?? (home ? "home" : null);
    const first = cityCandidate({ home, nowPlace, previous, now }, get);
    if (first || !nowPlace || previous === "home" || previous === null) return first;
    // مدينة تانية في نفس الرحلة: لو لسه ماتقالش لها سطر ومفيش سطر مدينة النهاردة.
    const id = cityId(nowPlace.city);
    const trip = tripCitiesFromSends(sends, now.toISOString().slice(0, 10));
    if (!id || trip.sentToday || trip.ids.size === 0 || trip.ids.has(id)) return null;
    return cityCandidate({ home, nowPlace, previous, now, secondCity: true }, get);
  } catch (e) {
    console.error("[decision] city context failed:", (e as Error).message);
    return null;
  }
}

// ── 4.5 Nightly Acceptance / Correction Metric Summary Helper ──────────────────

export interface NightlyAcceptSummary {
  from: string;
  to: string;
  totals: {
    shown: number;
    accepted: number;
    corrected: number;
    acceptRate: number;
    correctRate: number;
  };
  byKind: KindStats[];
  flags: {
    ok: string[];
    noisy: string[];
    wrong: string[];
    few: string[];
  };
  hasIssues: boolean;
  summaryLine: string;
}

const round2 = (n: number) => Math.round(n * 100) / 100;

/** Aggregates `acceptRate()` per-kind stats into a nightly summary without PII or user IDs. */
export function summarizeAcceptMetrics(
  stats: readonly KindStats[],
  from: string,
  to: string,
): NightlyAcceptSummary {
  let shown = 0;
  let accepted = 0;
  let corrected = 0;
  const flags: NightlyAcceptSummary["flags"] = { ok: [], noisy: [], wrong: [], few: [] };

  for (const row of stats) {
    shown += row.shown;
    accepted += row.accepted;
    corrected += row.corrected;
    flags[row.flag].push(row.kind);
  }

  const totalAcceptRate = shown > 0 ? round2(accepted / shown) : 0;
  const totalCorrectRate = shown > 0 ? round2(corrected / shown) : 0;
  const hasIssues = flags.noisy.length > 0 || flags.wrong.length > 0;

  const summaryLine = shown === 0
    ? "4.5 nightly: 0 shown"
    : `4.5 nightly: ${shown} shown, accept=${totalAcceptRate}, correct=${totalCorrectRate}` +
      (flags.wrong.length ? `, wrong=[${flags.wrong.join(",")}]` : "") +
      (flags.noisy.length ? `, noisy=[${flags.noisy.join(",")}]` : "");

  return {
    from,
    to,
    totals: {
      shown,
      accepted,
      corrected,
      acceptRate: totalAcceptRate,
      correctRate: totalCorrectRate,
    },
    byKind: [...stats],
    flags,
    hasIssues,
    summaryLine,
  };
}

/** Computes the 4.5 nightly summary directly from `zad_bandit_shown` and `zad_corrections` rows. */
export function buildNightlyAcceptSummary(
  shown: Parameters<typeof toEvents>[0],
  corrections: Parameters<typeof toEvents>[1],
  from: string,
  to: string,
): NightlyAcceptSummary {
  const stats = acceptRate(toEvents(shown, corrections), from, to);
  return summarizeAcceptMetrics(stats, from, to);
}

/**
 * Loads the last 24h aggregate acceptance/correction metrics from Supabase (no user IDs or PII selected).
 * Never throws; returns `null` if the query fails.
 */
export async function loadNightlyAcceptSummary(
  sb: SupabaseClient,
  now: Date = new Date(),
): Promise<NightlyAcceptSummary | null> {
  try {
    const to = now.toISOString();
    const from = new Date(now.getTime() - 86_400_000).toISOString();
    const [{ data: sh, error: shErr }, { data: co, error: coErr }] = await Promise.all([
      sb.from("zad_bandit_shown").select("kind,shown_at,settled_at,outcome").gte("shown_at", from).limit(5000),
      sb.from("zad_corrections").select("kind,created_at").gte("created_at", from).limit(5000),
    ]);
    if (shErr || coErr) {
      console.error("[decision] nightly accept metrics failed:", (shErr ?? coErr)?.message);
      return null;
    }
    return buildNightlyAcceptSummary(
      (sh ?? []) as Parameters<typeof toEvents>[0],
      (co ?? []) as Parameters<typeof toEvents>[1],
      from,
      to,
    );
  } catch (e) {
    console.error("[decision] nightly accept metrics failed:", (e as Error).message);
    return null;
  }
}
