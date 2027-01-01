# Does the OR optimizer (MILP path) change real day-plan decisions? Measured 2027-01-01

Proof level 1: made-up fixtures run locally, not production. Test: `supabase/functions/zad-brain/familyDayMilpCompare_test.ts`
(run `deno test --allow-all` on it and read the `MILP_TABLE` lines).

## How the two paths work
The day plan builds a problem (`buildFamilyDay`) and calls `solveFamilyScheduleConflictsMilp` (`_shared/or/familyMilp.ts`).
The default path is the engine's own search (`solveFamilyScheduleConflicts`). With `ZAD_OR_MILP=1` the same candidates and
the same scores go to an exact MILP solver. Its answer is used only if it scores strictly higher than the engine's best plan,
is feasible, and was proven optimal; otherwise the engine plan stands. The score is the same in both paths, so MILP can
only change the chosen plan when the engine's search missed a better one. Production state of the flag: unknown.

## Measured
Solver level (both paths run on the same problem; "milp solved" = the MILP returned a proven plan, not a fallback):

| Case | Default chosen (score / cost / load spread / options) | MILP chosen | Differ | MILP solved | Default pick is cheapest |
|---|---|---|---|---|---|
| p7-shaped desert trip, gear, budget 1200 | 560 / 650 / 0 / 5 | same | no | yes | yes |
| p8-shaped dad away, grandma heart, school drop-off, budget 400 | 1008 / 300 / 2 / 5 | same | no | yes | no |
| p9-shaped guests dinner, broken AC, budget 250 | 560 / 120 / 0 / 5 | same | no | yes | no |
| tight budget, two outings clash | 232 / 200 / 0 / 5 | same | no | yes | no |

Whole tool on the fixture home (flag off vs on, full answer text): 4 cases (doctor and outing; doctor, outing, driver trip
and tight money; medicine running out and milk; two outings and a doctor with no money known). Text identical in all 4.
The doctor and medicine parts were present in both answers in every case.

## What this shows
- On these 8 cases the MILP path changed no decision: same plan, same cost, same fairness load spread, same options.
- The MILP did solve (it did not silently fall back), so "no difference" means the engine's plan was already optimal on
  the shared score, not that the MILP was off.
- MILP never broke the budget or dropped a critical or medical task the default kept.

## What this does not show
- Not production: real families, real flag value and real data are unchecked.
- Only 8 small cases (3 to 4 tasks). MILP could differ on bigger days (up to its 12-task cap) where the engine's search is weaker.
- Fairness spread here is the count of tasks per person in the plan; the weekly errand fairness in `familyDayFairness.ts`
  acts on who gets an errand outside the solver, so it is the same in both paths by construction.
- "Cheapest" is among the 5 returned options only.
- So: no evidence yet that turning MILP on improves a real decision. Finding a case where it differs needs a larger or
  adversarial fixture or real anonymised days.
