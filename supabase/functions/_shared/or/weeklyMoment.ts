// 9.4 Weekly family moment: pick one, at most once a week. Pure, no I/O.

export type MomentKind = "thanks" | "outing" | "memory";
export interface ThanksFact { memberId: string; doneCount: number }
export interface OutingOption { id: string; cost: number; minAge: number; needsCalm: boolean }
export interface MemberNeed { memberId: string; age: number | null; needsCalm: boolean; dislikes: readonly string[] }
export interface PhotoMemory { id: string; takenOn: string }
export interface WeeklyMomentInput {
  today: string;
  enabled: boolean;
  lastSentOn: string | null;
  lastKind: MomentKind | null;
  lastThankedMemberId: string | null;
  thanks: readonly ThanksFact[];
  members: readonly MemberNeed[];
  outings: readonly OutingOption[];
  available: number | null;
  photos: readonly PhotoMemory[];
}
export type WeeklyMoment =
  | { kind: "thanks"; memberId: string; doneCount: number }
  | { kind: "outing"; outingId: string; cost: number }
  | { kind: "memory"; photoId: string; yearsAgo: number };

const DAY_MS = 86_400_000;
const MIN_THANKS = 3;

interface Ymd { y: number; m: number; d: number; ms: number }

function parseDate(s: string): Ymd {
  const match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(s);
  if (!match) throw new RangeError(`bad date: ${s}`);
  const y = Number(match[1]), m = Number(match[2]), d = Number(match[3]);
  const dt = new Date(Date.UTC(y, m - 1, d));
  // setUTCFullYear-style overflow (Feb 30 -> Mar 2) is caught by the round trip
  if (dt.getUTCFullYear() !== y || dt.getUTCMonth() !== m - 1 || dt.getUTCDate() !== d) {
    throw new RangeError(`not a real day: ${s}`);
  }
  return { y, m, d, ms: dt.getTime() };
}

function isLeap(y: number): boolean {
  return (y % 4 === 0 && y % 100 !== 0) || y % 400 === 0;
}

function memoryCandidate(today: Ymd, photos: readonly PhotoMemory[]): WeeklyMoment | null {
  let best: { id: string; years: number } | null = null;
  for (const p of photos) {
    const t = parseDate(p.takenOn);
    const years = today.y - t.y;
    if (years <= 0) continue;
    const sameDay = t.m === today.m && t.d === today.d;
    const leapDay = t.m === 2 && t.d === 29 && today.m === 2 && today.d === 28 && !isLeap(today.y);
    if (!sameDay && !leapDay) continue;
    if (!best || years > best.years || (years === best.years && p.id < best.id)) {
      best = { id: p.id, years };
    }
  }
  return best ? { kind: "memory", photoId: best.id, yearsAgo: best.years } : null;
}

function thanksCandidate(input: WeeklyMomentInput): WeeklyMoment | null {
  let best: ThanksFact | null = null;
  for (const t of input.thanks) {
    if (t.doneCount < MIN_THANKS || t.memberId === input.lastThankedMemberId) continue;
    if (!best || t.doneCount > best.doneCount || (t.doneCount === best.doneCount && t.memberId < best.memberId)) {
      best = t;
    }
  }
  return best ? { kind: "thanks", memberId: best.memberId, doneCount: best.doneCount } : null;
}

function outingCandidate(input: WeeklyMomentInput): WeeklyMoment | null {
  const { available, members } = input;
  if (available === null || !Number.isFinite(available) || members.length === 0) return null;
  let best: OutingOption | null = null;
  for (const o of input.outings) {
    if (o.cost * 10 > available) continue; // at most 10% of what is available
    const suits = members.every((m) =>
      (m.age ?? 0) >= o.minAge && !m.dislikes.includes(o.id)
    ) && (o.needsCalm || !members.some((m) => m.needsCalm));
    if (!suits) continue;
    if (!best || o.cost < best.cost || (o.cost === best.cost && o.id < best.id)) best = o;
  }
  return best ? { kind: "outing", outingId: best.id, cost: best.cost } : null;
}

export function pickWeeklyMoment(input: WeeklyMomentInput): WeeklyMoment | null {
  const today = parseDate(input.today);
  if (input.lastSentOn !== null) {
    const last = parseDate(input.lastSentOn);
    if (Math.floor((today.ms - last.ms) / DAY_MS) < 7) return null; // also covers a future date
  }
  if (!input.enabled) return null;

  const candidates = [
    memoryCandidate(today, input.photos),
    thanksCandidate(input),
    outingCandidate(input),
  ].filter((c): c is WeeklyMoment => c !== null);
  if (candidates.length === 0) return null;
  // rotate away from last week's kind unless it is the only option
  return candidates.find((c) => c.kind !== input.lastKind) ?? candidates[0];
}
