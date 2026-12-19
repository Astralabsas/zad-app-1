# 9.5 Away cover: share one member's duties while they are away or sick

Create exactly two files and touch nothing else:
- `supabase/functions/_shared/or/awayCover.ts`
- `supabase/functions/_shared/or/awayCover_test.ts`

Pure TypeScript. No imports except `jsr:@std/assert@1` in the test. No network, no database, no Date.now(), no randomness.

```ts
export type DutyKind = "chore" | "errand" | "medicine_follow_up";
export interface Duty { id: string; title: string; kind: DutyKind; minutes: number; dueIso: string }
export interface Helper { id: string; name: string; isMinor: boolean; canDrive: boolean; freeMinutes: number }
export interface AwayCoverInput { awayFromIso: string; awayUntilIso: string; duties: readonly Duty[]; helpers: readonly Helper[] }
export interface Assignment { dutyId: string; helperId: string; returnsAtIso: string }
export interface AwayCoverPlan { assignments: Assignment[]; uncovered: Array<{ dutyId: string; reason: "no_one_allowed" | "no_time" }> }
export function planAwayCover(input: AwayCoverInput): AwayCoverPlan;
export function dutiesBackNow(assignments: readonly Assignment[], nowIso: string): string[];
```

Rules:
1. Only duties with `awayFromIso <= dueIso < awayUntilIso` are planned. Others appear nowhere in the result. Compare with `Date.parse`, never as strings.
2. A minor never gets `medicine_follow_up` or `errand`. An `errand` needs `canDrive`. If no helper is allowed: `uncovered` with `no_one_allowed`.
3. Order duties: `medicine_follow_up` first, then `errand`, then `chore`; inside a kind by due time, then by `id`.
4. Give each duty to the allowed helper with the fewest minutes assigned so far whose remaining free time (`freeMinutes` minus assigned) is at least `minutes`. Ties go to the smaller `id`. If allowed helpers exist but none has time: `uncovered` with `no_time`.
5. `returnsAtIso` is `awayUntilIso` unchanged. `dutiesBackNow` returns the `dutyId`s whose `returnsAtIso` is at or before `nowIso`.
6. Throw `RangeError` when a date does not parse, when `awayUntilIso <= awayFromIso`, or when `minutes` or `freeMinutes` is negative or not finite.
7. Never mutate the input.

Tests, one `Deno.test` each, with exact `assertEquals` on the whole plan: out-of-window duty ignored (include one written with a `+02:00` offset); a minor gets a chore but never medicine; errand without a driver is `no_one_allowed`; balance across two helpers (duties of 30, 20, 20 minutes as chores, helpers a and b with 60 free: a gets the first, b gets the second and third); `no_time`; `dutiesBackNow` before and at the return moment; every `RangeError` case with `assertThrows`; input is unchanged after the call.

Style: short comments, only where the reason is not obvious.

## Done means
deno check supabase/functions/_shared/or/awayCover.ts
deno test supabase/functions/_shared/or/awayCover_test.ts
