# Worker notes

Read this first if you were handed one slice of the plan. It replaces re-exploring the repo. The plan itself is
[`ZAD_ONE_PRODUCT_PLAN.md`](./ZAD_ONE_PRODUCT_PLAN.md); read only the row you were given.

## How a slice runs

1. One slice, one branch, one worktree, one owner. Branch from `origin/main`.
2. Before you start, read the «Where this stands» section of the slice's PR. That is where the last worker stopped.
3. Push after every commit. Work that is not pushed is lost when the codespace dies.
4. **Stop at 40 tool calls, or earlier if your context is filling up.** Push, update «Where this stands», and report.
   A fresh worker continues from the PR. Do not carry on in a long context.
5. The manager reviews the diff and merges. A worker never merges, and never marks a PR ready.

## «Where this stands» (in the PR body, kept current)

- **Done:** each item with the command that proves it and its real exit code.
- **Next:** the one next step, with file and line.
- **Tried and failed:** what, and what it rules out.
- **Not checked:** say it plainly.

## Tools

- Flutter 3.47.9 for `analyze` and `test` only. In every new worktree: `cp env.example.json env.json`, then
  `flutter pub get`. The first test run in a worktree is slow because it compiles shaders. Run the target file, not
  the whole suite; the machine is small and other workers share it.
- Run one Flutter test at a time across all worktrees, with a time limit:
  `flock <scratchpad>/flutter.lock timeout -k 5 400 flutter test <file>`. On 27/12, runs in three worktrees died with
  «The Dart compiler exited unexpectedly» and then hung. That line is a tool crash, not a test result: run it again.
- Deno: `curl -fsSL https://deno.land/install.sh | DENO_INSTALL=$HOME/.deno sh`, then `~/.deno/bin/deno`.
- Never locally: `flutter build`, the Android SDK, an emulator, Docker. Never run SQL by hand on production.
- agy (Antigravity CLI) runs headless only with allow rules, never with `--dangerously-skip-permissions`:
  `agy --mode plan --settings <file> -p "<task>"`. The file holds
  `{"permissions":{"allow":["command(grep)","command(ls)","command(find)","command(head)","command(tail)","command(cat)","command(wc)","command(sort)","command(git grep)","command(git log)"]}}`.
  A rule names the command only: `command(grep)` works, `command(grep *)` does not. A command that is not on the list is
  denied, and the run ends with no output. Tell it to run each command on its own, with no pipes.
- Stop only processes you started.

## Traps already paid for

- `flutter-pr-check.yml` runs only on PRs whose base is `main`. A PR into `release/one-product` gets no Flutter check,
  so its Flutter tests must be run by hand and reported.
- The Vercel check is always red. Ignore it.
- A SQL test does nothing in CI until it has a line in `LIST` in `edge-functions.yml`: scaffold, migrations in order,
  the test last.
- A migration version must be greater than every one on `main`, on the release branch and in open PRs.
- A merge to `main` cancels the app build that is running there. After a release merge, nothing else goes to `main`
  until «Build Flutter Debug APK» has finished.
- `[production]` in a commit message on `main` publishes to every customer. Only the manager writes it, and only when
  the owner asked.
- The button walk's `DEAD` means «no text changed». It is a false alarm for a chosen tab, a look change and the phone's
  share sheet. Open the screenshot and read the handler before fixing anything.
- A reminder's page is guessed from its title in `notification_source.dart`. A new title in `agentTaskNotice`
  (`zad-brain/shared.ts`) needs a line there and in its test, or tapping it opens nothing.
- A failure on the release branch may come from the branch itself. Merge its latest commit before you debug.
- Every fixed rule that reads a customer's words needs everyday sentences that must not trigger it, in
  `supabase/functions/zad-brain/everyday_test.ts`.
- The plan file has one owner, the main session, on one docs branch, updated right after each merge. The pane shows the
  newest saved version from any branch, so a copy edited on a slice's branch hides the other rows' progress.

This repo is public: no keys, no customer data, and no security incident details in code, commits, PRs or these notes.
