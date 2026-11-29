/**
 * م٤.٥ مضاعفات المواسم: مضاعف لكل شهر (١٢ رقم متوسطهم ١) متعلَّم من تاريخ البيت نفسه، ونقطة بداية
 * (cold-start) من بيوت شبيهة. دوال صافية: من غير شبكة ولا قاعدة بيانات.
 *
 * الخصوصية: المدخل من البيوت الشبيهة إحصاءات مجمّعة جاهزة بس ([PeerGroupStats])، مفيش أي سجل فردي في الواجهة.
 * ولو المجموعة أقل من [MIN_PEER_GROUP] بيت بنرجّع null، عشان مضاعفات مجموعة صغيرة ممكن تكشف بيت واحد.
 *
 * الزمن `t` رقم شهر تصاعدي (٠، ١، ٢...)، والشهر في السنة = (t + startMonth) mod 12.
 */

import type { BacktestEvent, Predictor } from "./backtest.ts";

/** أقل حجم لمجموعة البيوت الشبيهة (k-anonymity). */
export const MIN_PEER_GROUP = 5;
/** وزن المضاعف المبدئي بعدد الشهور: المبدئي بيساوي نص مشاهدة. */
export const PRIOR_WEIGHT_MONTHS = 0.5;

export interface PeerGroupStats {
  /** عدد البيوت في المجموعة (مش أسمائهم). */
  groupSize: number;
  /** مضاعفات المجموعة المجمّعة، ١٢ رقم موجب. */
  multipliers: readonly number[];
}

export function monthOfYear(t: number, startMonth = 0): number {
  return (((Math.round(t) + startMonth) % 12) + 12) % 12;
}

function validMultipliers(m: readonly number[]): boolean {
  return m.length === 12 && m.every((x) => Number.isFinite(x) && x > 0);
}

/** بيظبط المتوسط على ١ بالظبط. */
function normalize(m: readonly number[]): number[] {
  const mean = m.reduce((s, x) => s + x, 0) / m.length;
  return m.map((x) => x / mean);
}

/**
 * مضاعفات نقطة البداية من بيوت شبيهة. null لو المجموعة أقل من k (الافتراضي ٥) أو الأرقام مش سليمة.
 */
export function peerBaseline(
  stats: PeerGroupStats | null | undefined,
  k = MIN_PEER_GROUP,
): number[] | null {
  if (!stats) return null;
  const minK = Math.max(MIN_PEER_GROUP, k); // الحد الأدنى مابينزلش عن ٥ حتى لو المستدعي طلب أقل
  if (!Number.isInteger(stats.groupSize) || stats.groupSize < minK) return null;
  if (!validMultipliers(stats.multipliers)) return null;
  return normalize(stats.multipliers);
}

export interface LearnOptions {
  /** شهر السنة (٠..١١) لـt=٠. الافتراضي ٠. */
  startMonth?: number;
  /** مضاعفات مبدئية (من البيوت الشبيهة) للشهور اللي مالهاش مشاهدات. الافتراضي ١. */
  prior?: readonly number[] | null;
}

/**
 * بيتعلم مضاعفات البيت من تاريخه: متوسط كل شهر على المتوسط العام، مع شدّ ناحية المبدئي لما المشاهدات قليلة.
 * null لو التاريخ مايغطيش على الأقل شهرين مختلفين أو متوسطه صفر (مفيش موسم يتعلم منه).
 */
export function learnMultipliers(
  history: readonly BacktestEvent[],
  opts?: LearnOptions,
): number[] | null {
  const start = opts?.startMonth ?? 0;
  const prior = opts?.prior && validMultipliers(opts.prior)
    ? normalize(opts.prior)
    : new Array<number>(12).fill(1);
  const sum = new Array<number>(12).fill(0);
  const cnt = new Array<number>(12).fill(0);
  let total = 0;
  let n = 0;
  for (const e of history) {
    if (!Number.isFinite(e.value) || e.value < 0) continue;
    const m = monthOfYear(e.t, start);
    sum[m] += e.value;
    cnt[m]++;
    total += e.value;
    n++;
  }
  if (n === 0 || total <= 0 || cnt.filter((c) => c > 0).length < 2) return null;
  // المتوسط العام من متوسطات الشهور (مش من كل المشاهدات) عشان شهر متكرر أكتر مايحيّزش المضاعفات.
  const means = sum.flatMap((s, m) => (cnt[m] > 0 ? [s / cnt[m]] : []));
  const overall = means.reduce((a, b) => a + b, 0) / means.length;
  const raw = sum.map((s, m) => {
    if (cnt[m] === 0) return prior[m];
    const own = s / cnt[m] / overall;
    return (own * cnt[m] + prior[m] * PRIOR_WEIGHT_MONTHS) /
      (cnt[m] + PRIOR_WEIGHT_MONTHS);
  });
  // مضاعف صفر مايتقبلش (بيكسر القسمة): حد أدنى صغير.
  return normalize(raw.map((x) => Math.max(0.05, x)));
}

/** مضاعفات الشهر: من البيت لو اتعلّمت، وإلا من البيوت الشبيهة، وإلا null (يعني مفيش موسم). */
export function resolveMultipliers(
  history: readonly BacktestEvent[],
  peers: PeerGroupStats | null | undefined,
  opts?: { startMonth?: number; k?: number },
): { multipliers: number[]; source: "own" | "peers" } | null {
  const peer = peerBaseline(peers, opts?.k);
  const own = learnMultipliers(history, {
    startMonth: opts?.startMonth,
    prior: peer,
  });
  if (own) return { multipliers: own, source: "own" };
  if (peer) return { multipliers: peer, source: "peers" };
  return null;
}

/**
 * متنبّئ موسمي لـbacktest: مستوى مُزال منه الموسم × مضاعف شهر الهدف. من غير مضاعفات بيرجع لمتوسط التاريخ.
 */
export function seasonalPredictor(
  opts?: { startMonth?: number; peers?: PeerGroupStats | null },
): Predictor {
  const start = opts?.startMonth ?? 0;
  return (history, t) => {
    if (history.length === 0) return { predicted: 0 };
    const r = resolveMultipliers(history, opts?.peers, { startMonth: start });
    const mult = r?.multipliers ?? new Array<number>(12).fill(1);
    const recent = history.slice(-12);
    const level =
      recent.reduce((s, e) => s + e.value / mult[monthOfYear(e.t, start)], 0) /
      recent.length;
    return { predicted: level * mult[monthOfYear(t, start)] };
  };
}
