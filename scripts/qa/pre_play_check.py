#!/usr/bin/env python3
"""Read-only pre-Play-release checks for the Zad repo.

Prints PASS/FAIL per check and exits 1 if any check FAILs.
Stdlib only, no network, no builds.
"""
import argparse
import fnmatch
import os
import re
import subprocess
import sys
from collections import Counter

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
MIN_TARGET_SDK = 35

results = []


def report(name, ok, detail=""):
    status = "PASS" if ok else "FAIL"
    results.append(ok)
    line = f"{status}  {name}"
    if detail:
        line += f" -- {detail}"
    print(line)


def check_pubspec(last_build):
    path = os.path.join(REPO, "zad_flutter", "pubspec.yaml")
    name = "pubspec version build > last uploaded"
    if not os.path.isfile(path):
        report(name, False, "zad_flutter/pubspec.yaml missing")
        return
    with open(path, encoding="utf-8") as f:
        text = f.read()
    m = re.search(r"^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$", text, re.M)
    if not m:
        report(name, False, "no version: x.y.z+N line found")
        return
    build = int(m.group(2))
    # CI gives the bundle its run number as versionCode; pubspec's build then
    # only matters for a bundle built by hand.
    workflow = os.path.join(REPO, ".github", "workflows", "build-debug-apk.yml")
    ci_numbers = False
    if os.path.isfile(workflow):
        with open(workflow, encoding="utf-8") as f:
            ci_numbers = '--build-number="$GITHUB_RUN_NUMBER"' in f.read()
    note = f"version {m.group(1)}+{build}, floor {last_build}"
    if ci_numbers:
        note += "; CI bundles use the run number"
    report(name, ci_numbers or build > last_build, note)


def check_android():
    android = os.path.join(REPO, "zad_flutter", "android")
    name = "android targetSdk/compileSdk"
    if not os.path.isdir(android):
        report(name, False, "zad_flutter/android missing")
        return
    target_lines, compile_lines = [], []
    for root, _dirs, files in os.walk(android):
        if "build" in root.split(os.sep) or ".gradle" in root.split(os.sep):
            continue
        for fn in files:
            if not fn.endswith((".kts", ".gradle", ".properties", ".toml")):
                continue
            p = os.path.join(root, fn)
            rel = os.path.relpath(p, REPO)
            with open(p, encoding="utf-8", errors="replace") as f:
                for i, line in enumerate(f, 1):
                    stripped = line.strip()
                    if stripped.startswith("//") or stripped.startswith("#"):
                        continue
                    if re.search(r"\btargetSdk(Version)?\b\s*[=:]", line):
                        target_lines.append(f"{rel}:{i}: {stripped}")
                    if re.search(r"\bcompileSdk(Version)?\b\s*[=:]", line):
                        compile_lines.append(f"{rel}:{i}: {stripped}")
    for l in target_lines:
        print(f"      {l}")
    for l in compile_lines:
        print(f"      {l}")
    if not target_lines:
        report(name, False, "no targetSdk found")
        return
    literal_values = []
    indirect = False
    for l in target_lines:
        m = re.search(r"\btargetSdk(?:Version)?\s*[=:]\s*(\d+)\b", l)
        if m:
            literal_values.append(int(m.group(1)))
        else:
            indirect = True
    if literal_values and min(literal_values) < MIN_TARGET_SDK:
        report(name, False, f"literal targetSdk {min(literal_values)} < {MIN_TARGET_SDK}")
        return
    note = "targetSdk is indirect (not a literal, not resolved)" if indirect else "targetSdk literal ok"
    report(name, True, note)


def check_workflow():
    path = os.path.join(REPO, ".github", "workflows", "build-debug-apk.yml")
    name = "build-debug-apk.yml has 'flutter build appbundle --release'"
    if not os.path.isfile(path):
        report(name, False, "workflow file missing")
        return
    with open(path, encoding="utf-8") as f:
        ok = "flutter build appbundle --release" in f.read()
    report(name, ok)


def check_migrations():
    d = os.path.join(REPO, "supabase", "migrations")
    name = "no duplicate migration timestamp prefix"
    if not os.path.isdir(d):
        report(name, False, "supabase/migrations missing")
        return
    prefixes = []
    for fn in os.listdir(d):
        m = re.match(r"^(\d+)_", fn)
        if m:
            prefixes.append((m.group(1), fn))
    counts = Counter(p for p, _ in prefixes)
    dups = sorted(p for p, c in counts.items() if c > 1)
    if dups:
        detail = "; ".join(
            f"{p}: " + ", ".join(sorted(fn for q, fn in prefixes if q == p)) for p in dups
        )
        report(name, False, detail)
    else:
        report(name, True, f"{len(prefixes)} prefixed files")


def check_tracked_secrets():
    name = "no tracked keystore/key.properties/service-account files"
    try:
        out = subprocess.run(
            ["git", "ls-files"], cwd=REPO, capture_output=True, text=True, check=True
        ).stdout
    except (subprocess.CalledProcessError, FileNotFoundError) as e:
        report(name, False, f"git ls-files failed: {e}")
        return
    patterns = ["*.jks", "*.keystore", "key.properties", "*service-account*.json"]
    hits = []
    for path in out.splitlines():
        base = os.path.basename(path)
        if any(fnmatch.fnmatch(base, pat) for pat in patterns):
            hits.append(path)
    if hits:
        report(name, False, ", ".join(hits))
    else:
        report(name, True)


def check_listing():
    path = os.path.join(REPO, "docs", "agent", "PLAY_STORE_LISTING.md")
    report("docs/agent/PLAY_STORE_LISTING.md exists", os.path.isfile(path))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--last-build",
        type=int,
        default=18,
        help="highest build number already uploaded; pubspec N must be greater (default 18)",
    )
    args = parser.parse_args()

    check_pubspec(args.last_build)
    check_android()
    check_workflow()
    check_migrations()
    check_tracked_secrets()
    check_listing()

    failed = results.count(False)
    print(f"{len(results) - failed} passed, {failed} failed")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
