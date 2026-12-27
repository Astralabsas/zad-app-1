#!/usr/bin/env python3
"""review-worker.py <pr-number> <provider:model>

Free second pair of eyes: sends a PR diff to Groq/Gemini and prints at most 5 likely bugs.
Read-only: never comments on GitHub, never edits files. Claude still decides.
"""
import importlib.util, os, subprocess, sys

spec = importlib.util.spec_from_file_location("mw", os.path.join(os.path.dirname(__file__), "mini-worker.py"))
mw = importlib.util.module_from_spec(spec); spec.loader.exec_module(mw)

pr, target = sys.argv[1], sys.argv[2]
provider, model = (target.split(":", 1) + [""])[:2]
diff = subprocess.run(["gh", "pr", "diff", pr], capture_output=True, text=True, check=True).stdout
diff = diff[:60000]  # shortcut: big PRs are cut, review the rest by hand
prompt = ("Review this diff for real bugs only: wrong logic, data leaks across users, missing user_id filters, "
          "money math errors, flags that are on by default. The code type-checks, so never report missing imports or undefined names (they exist outside the diff). Ignore style. Reply with at most 5 lines, "
          "each 'file:line - problem'. If nothing is wrong reply exactly 'NO BUGS'.\n\n" + diff)
print(mw.call(provider, model, prompt).strip())
