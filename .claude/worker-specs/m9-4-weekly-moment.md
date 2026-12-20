# 9.4 Weekly family moment: pick one, at most once a week

Create exactly two files and touch nothing else:
- `supabase/functions/_shared/or/weeklyMoment.ts`
- `supabase/functions/_shared/or/weeklyMoment_test.ts`

Pure TypeScript. No imports except `jsr:@std/assert@1` in the test. No network, no database, no Date.now(), no randomness.

```ts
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
export function pickWeeklyMoment(input: WeeklyMomentInput): WeeklyMoment | null;
```

All dates are `YYYY-MM-DD`. Use UTC midnight for day arithmetic.

Rules:
1. Return null when `enabled` is false, or when `lastSentOn` is less than 7 whole days before `today` (exactly 7 days is allowed). A `lastSentOn` after `today` also returns null.
2. `thanks` candidate: the member with the highest `doneCount`, which must be at least 3, who is not `lastThankedMemberId`. Ties go to the smaller `memberId`.
3. `outing` candidate: allowed only when `available` is a finite number and the cost is at most 10% of it. It must suit everyone: every member has a known age that is at least `minAge` (a null age counts as 0); if any member needs calm the outing must have `needsCalm: true`; nobody lists its `id` in `dislikes`. Pick the cheapest, ties by smaller `id`. No members means no outing.
4. `memory` candidate: a photo with the same month and day as `today` in an earlier year. Pick the oldest, ties by smaller `id`. `yearsAgo` is the year difference. A photo from 29 February matches 28 February in a non-leap year.
5. Order of preference: `memory`, `thanks`, `outing`. If the preferred candidate has the same kind as `lastKind` and another kind also has a candidate, take the next kind that has one. If it is the only one, take it.
6. Throw `RangeError` for a date that is not a real calendar day (for example `2026-02-30`).
7. Never mutate the input.

Tests, one `Deno.test` each, with exact `assertEquals`: disabled; 6 days vs exactly 7 days; thanks threshold and skipping last week's person; an outing one unit above 10% is refused and exactly 10% is accepted; one member with a null age blocks an outing with `minAge` 3; calm rule; dislikes; memory picks the oldest with the right `yearsAgo`; 29 February in 2027; `lastKind` rotation and the single-candidate exception; `RangeError` with `assertThrows`; input unchanged.

Style: short comments, only where the reason is not obvious.

## Done means
deno check supabase/functions/_shared/or/weeklyMoment.ts
deno test supabase/functions/_shared/or/weeklyMoment_test.ts
