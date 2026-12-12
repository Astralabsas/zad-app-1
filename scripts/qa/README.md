# Test-family seeder

Creates fixed test households on the production backend through the public API only
(anon key + each user's own JWT; no service-role key, no SQL). Accounts are
`zad.fam.<code>.<role>.20261212@example.com`.

```sh
export SUPABASE_ANON_KEY=<public anon key>        # SUPABASE_URL defaults to the production project
deno run -A scripts/qa/seed_test_family.ts --family sa --dry-run   # print the plan only
deno run -A scripts/qa/seed_test_family.ts --family sa             # one family
deno run -A scripts/qa/seed_test_family.ts --all                   # all families
```

- Families live in `families.ts` (sa, ae, kw, qa, bh, om, eg, tr_eg). The Saudi son is the
  US student (market US/USD).
- Passwords are generated on the first run and kept in `zad_flutter/build/qa_family.json`
  (gitignored, mode 600). They are never printed. Keep a copy of the anon key there too
  (e.g. `zad_flutter/build/qa_env.sh`) so a new session can `source` it.
- Re-runnable: signs in instead of signing up, skips family create/join if already a member,
  uses stable `client_event_id` + deterministic `item_id` per item, and checks existing
  chores/allowance before assigning. A second run reports `:already` for door writes.
- The output ends with per-family counts and every step the server refused, with its reason.
  Refusals are product gaps worth reading.
- Pharmacy and shopping rows are written with direct upserts because the app writes them
  that way (no `zad_commit_my_intent` kind for them).
