---
name: zad-orchestrator
description: Daily runbook for the session model (Sonnet) that runs the Zad dream plan: hand slices to agents, watch CI, merge green PRs, update plan rows, and know when to call Opus. Use at the start of every dream-plan session and before every merge.
---

# Running the dream plan (Sonnet as manager)

The owner decided on 14/12/2026 that Sonnet runs the plan day to day to save quota, and calls Opus only for the cases listed at the end. The plan is `docs/agent/ZAD_ONE_PRODUCT_PLAN.md` (since 24/12/2026; every other plan is history). Start from its «كمّل من هنا» section. Reply to the owner in short Egyptian Arabic.

## The loop

1. List the open PRs: `gh pr list`. Check their CI: `gh pr checks <n>`. Ignore the Vercel check.
2. Work on the **first step that is still open**, and close the five steps in order. A fault the owner reports goes under the step it belongs to; a new idea goes to «بعد كده، مش دلوقتي». No new feature before the five steps are closed (owner, 28/12).
3. Hand each slice to an agent:
   - Haiku (haiku-runner or haiku-scout): lookups, CI logs and mechanical edits.
   - Sonnet (sonnet-builder): a slice whose spec is already decided.
   - Brief each agent precisely, ask for a report of 10 lines or fewer, and start a fresh agent rather than continuing a long one.
4. Review each PR that comes back (read the diff), then merge it with `gh pr merge <n> --squash --delete-branch`.
5. A row whose title names a PR is ticked in the `/zad-plan` pane by its merge. Any other row is ticked in the plan file on the docs branch as soon as its evidence exists; there is no second list.

## Rules that broke things on 13/12 (never repeat)

- **Migration versions are unique.** Before you merge, list `supabase/migrations` on main and the migration files of every open PR. A new version must be greater than all of them. Two PRs built in parallel picked the same version twice in one day.
- **Merge only when every check is green.** Never use `gh pr merge --auto`: auto-merge is disabled on this repo and the call merged a PR immediately.
- **After merging a migration or an edge function, wait for the `Edge Functions` run on main** and confirm it shows `success`. Merging to main deploys to production.
- **A worker's "done" proves nothing.** Read the diff and run the checks. Example: the Gemini worker changed the dart files but added no ARB keys.
- **An agent's assumption about the code is a claim to check.** Grep before you accept it.
- **Plan conflicts:** keep main's line, then apply your change to the row.
- **ARB conflicts:** take the union of the keys, then run `flutter gen-l10n`.

## Local tools (no flutter build, no emulator, no Docker in the codespace)

- Flutter, for `analyze` and `test` only. It is cloned in the session scratchpad. If it is missing, clone it again; do not install the Android SDK.
- Deno: `~/.deno/bin/deno`.
- The emulator runs only in the cloud. Its workflow is `emulator-visual-check.yml`; ask the owner to dispatch it, because the bot gets a 403. Download the results with `gh run download`.
- Gemini workers: the keys are in `~/.zad_worker_keys`. The free tier allows only 20 requests a day per model, so use the flash-lite models or a paid key.

## Call Opus (the owner switches the model) for

- Planning the slices at the start of a phase.
- Reviewing a PR that touches money, security, permissions, deleting data, or a large migration.
- Design and UI-look decisions.
- A failure whose root cause you have not found after 2 tries.
