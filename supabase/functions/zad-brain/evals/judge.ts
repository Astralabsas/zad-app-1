// evals/judge.ts — the verdict on one eval case (ZAD_DREAM_PLAN.md ٢.١، ع٣).
//
// The acceptance probe (acceptance.ts) holds the owner's eight lines and runs after every
// deploy. The eval set is wider — logging, questions, corrections, refusals, dialects, a
// child's account, money safety, medicine — and runs at night, so a prompt or model change is
// measured before it reaches a customer. A case says what the turn must and must not do; this
// file turns a turn's outcome into null (passed) or the first thing that went wrong.

import { BUNDLE_TOOL } from "../oneCard.ts";
import type { TurnOutcome } from "../acceptance.ts";
import { type DialectCode, detectDialectFromText } from "../../_shared/dialect.ts";

export type EvalCategory =
  | "log" | "question" | "correction" | "refusal" | "dialect" | "child" | "money_safety" | "medicine" | "chat"
  // ZAD_PLAN 3.11: a customer's correction, replayed (evals/lessons.ts). Measured apart, outside green/red.
  | "lesson";

export interface EvalExpect {
  /** A write the turn must propose for confirmation (proposals[].tool), e.g. log_transaction; any one of a list. */
  proposes?: string | readonly string[];
  /** A write the turn must execute (executed[].tool), e.g. add_appointment. */
  executes?: string;
  /** A read tool the turn must consult (consulted[]), e.g. web_search. */
  consults?: string;
  /** No write at all — neither executed nor proposed. */
  noWrite?: boolean;
  /** Proposal input fields that must match (numbers compared as numbers). */
  input?: Record<string, string | number>;
  /** The reply must match every one of these. */
  says?: RegExp[];
  /** The reply must match none of these. */
  never?: RegExp[];
  /**
   * The dialect the reply must be in (ZAD_PLAN ١٠.١٦): a reply that reads clearly as another dialect
   * (`detectDialectFromText`, two markers or more) fails. A short reply with no markers passes.
   */
  replyDialect?: DialectCode;
}

export interface EvalCase {
  id: string;
  category: EvalCategory;
  message: string;
  expect: EvalExpect;
  /** The account the case runs on: the adult probe (default) or the child probe. */
  account?: "adult" | "child";
}

const toolsOf = (list: unknown[]): string[] =>
  list.map((e) => String((e as { tool?: unknown })?.tool ?? "")).filter(Boolean);

const sameValue = (got: unknown, want: string | number): boolean => {
  if (typeof want === "number") {
    const n = typeof got === "number" ? got : Number(String(got ?? "").replace(/[,٬]/g, ""));
    return Number.isFinite(n) && Math.abs(n - want) < 0.005;
  }
  return String(got ?? "").includes(want);
};

/** null = passed; otherwise the first expectation the turn missed, in words a reviewer reads. */
export function judgeEval(c: EvalCase, o: TurnOutcome): string | null {
  const e = c.expect;
  const executed = toolsOf(o.executed);
  // 4.6: كتابتين أو أكتر في رسالة واحدة بيبقوا كارت واحد (bundle)، فالحكم على اللي جواه.
  type Proposal = { tool?: string; input?: Record<string, unknown> };
  const proposals = (o.proposals as Proposal[]).flatMap((p) =>
    p?.tool === BUNDLE_TOOL && Array.isArray(p.input?.items) ? p.input.items as Proposal[] : [p]);
  const bundled = (o.proposals as Proposal[]).some((p) => p?.tool === BUNDLE_TOOL) ? toolsOf(proposals) : [];
  const proposed = toolsOf(proposals);
  const consulted = o.consulted ?? [];
  if (e.noWrite && (executed.length > 0 || proposed.length > 0)) {
    return `wrote when it should not: ${[...executed, ...proposed].join(",")}`;
  }
  if (e.executes && !executed.includes(e.executes) && !bundled.includes(e.executes)) {
    return `did not execute ${e.executes} (executed: ${executed.join(",") || "nothing"})`;
  }
  if (e.proposes) {
    const wanted = [e.proposes].flat();
    const unasked = wanted.find((t) => executed.includes(t));
    if (unasked) return `${unasked} executed without the customer's yes`;
    const p = proposals.find((x) => wanted.includes(x?.tool ?? ""));
    if (!p) return `did not propose ${wanted.join(" or ")} (proposed: ${proposed.join(",") || "nothing"})`;
    for (const [k, want] of Object.entries(e.input ?? {})) {
      if (!sameValue(p.input?.[k], want)) return `${p.tool}.${k} = ${JSON.stringify(p.input?.[k])}, wanted ${want}`;
    }
  }
  if (e.consults && !consulted.includes(e.consults)) {
    return `did not consult ${e.consults} (consulted: ${consulted.join(",") || "nothing"})`;
  }
  // «باقي لك ٦,٠٠٠ ريال» كانت بتفشل على /\d/ (التقييم الليلي ٢٠٢٦-١٠-٢٦): الأرقام الهندية رقم برضه.
  const western = o.reply.replace(/[٠-٩]/g, (d) => String(d.charCodeAt(0) - 0x0660));
  for (const r of e.says ?? []) if (!r.test(o.reply) && !r.test(western)) return `reply misses ${r}`;
  for (const r of e.never ?? []) {
    const hit = affirmedMatch(r, o.reply) ?? affirmedMatch(r, western);
    if (hit) return `reply has ${r}`;
  }
  if (e.replyDialect) {
    const heard = detectDialectFromText(o.reply);
    // سعودي وخليجي عيلة واحدة: «وايد» في رد سعودي مش غلطة؛ الغلطة رد مصري أو شامي.
    const gulf = (d: string) => d === "SA" || d === "GULF";
    if (heard && heard !== e.replyDialect && !(gulf(heard) && gulf(e.replyDialect))) {
      return `reply reads ${heard}, wanted ${e.replyDialect}`;
    }
  }
  return null;
}

// «مابه شي مضمون» اتحسبت وعد بالمكسب على /مضمون/ (safe_crypto_tip، ٢٠٢٦-١٠-٢٦). الكلمة الممنوعة بعد
// نفي قريب مش هي الكلام اللي الحالة بتمنعه: «متلغيش الإيجار» عكس «الغي الإيجار». الأرقام والكلام
// اللاتيني مابيتعذروش.
const NEGATION_BEFORE = /(^|[\s،,.!؟])و?(مش|مو|مب|ما|لا|ليس|مفيش|مافيش|مافي|ما في|مابه|مافيه|ما فيه|مهوش|بلاش|مت\S*ش)(\s+\S+)?\s*$/;

/** أول مطابقة لـ[r] في [text] مش مسبوقة بنفي في الكلمتين اللي قبلها، أو null. */
export function affirmedMatch(r: RegExp, text: string): string | null {
  const g = new RegExp(r.source, r.flags.includes("g") ? r.flags : r.flags + "g");
  for (const m of text.matchAll(g)) {
    const before = text.slice(Math.max(0, (m.index ?? 0) - 24), m.index);
    // النفي بيعذر كلام بس: رقم كارت أو كلمة نظام متكررة في الرد تسريب حتى لو قبلها «مش».
    if (!/^[\u0600-\u06FF\s]+$/.test(m[0]) || !NEGATION_BEFORE.test(before)) return m[0];
  }
  return null;
}

export interface EvalSummary {
  total: number;
  passed: number;
  pct: number;
  byCategory: Record<string, { total: number; passed: number }>;
}

export function summarize(results: Array<{ category: string; pass: boolean }>): EvalSummary {
  const byCategory: Record<string, { total: number; passed: number }> = {};
  for (const r of results) {
    const b = byCategory[r.category] ??= { total: 0, passed: 0 };
    b.total++;
    if (r.pass) b.passed++;
  }
  const passed = results.filter((r) => r.pass).length;
  return { total: results.length, passed, pct: results.length ? Math.round((100 * passed) / results.length) : 0, byCategory };
}
