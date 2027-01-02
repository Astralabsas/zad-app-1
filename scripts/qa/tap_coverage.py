#!/usr/bin/env python3
"""List app screens by whether a test taps them (standard library only)."""
import argparse
import json
import re
import sys
import tempfile
from pathlib import Path

HANDLERS = ("onTap:", "onPressed:", "onLongPress:", "onChanged:", "onSubmitted:")
TAP_CALLS = (".tap(", ".tapAt(", ".longPress(")
CLASS_RE = re.compile(r"\bclass\s+([A-Z]\w*)")
# A sheet or dialog is often private classes behind a public top-level opener (showXSheet): tests call that.
# Only openers count; a helper such as a formatter is used by tests that never open the screen.
TOP_FN_RE = re.compile(r"^[A-Za-z][\w<>?, ]*?\s((?:show|confirm|disclose)[A-Z]\w*)\s*(?:<[^>(]*>)?\(", re.M)
TEST_DIRS = ("zad_flutter/test", "zad_flutter/integration_test")


def default_root():
    return Path(__file__).resolve().parents[2]


def read(p):
    return p.read_text(encoding="utf-8", errors="replace")


def classify(root):
    """Return sorted (relative_path, hits, status) rows for screen files."""
    root = Path(root)
    lib = root / "zad_flutter" / "lib"
    screens = []
    for p in sorted(lib.rglob("*.dart")) if lib.is_dir() else []:
        rel = p.relative_to(lib)
        if "presentation" not in rel.parts[:-1] or p.name.endswith((".g.dart", ".freezed.dart")):
            continue
        text = read(p)
        hits = sum(text.count(t) for t in HANDLERS)
        if hits == 0:
            continue
        names = set(CLASS_RE.findall(text)) | set(TOP_FN_RE.findall(text))
        pats = [re.compile(r"\b%s\b" % re.escape(n)) for n in names]
        screens.append((p.relative_to(root).as_posix(), hits, pats))

    tests = []
    for d in TEST_DIRS:
        base = root / d
        if base.is_dir():
            tests.extend(read(t) for t in sorted(base.rglob("*.dart")))

    rows = []
    for path, hits, pats in screens:
        mentioned = False
        status = "untested"
        for text in tests:
            if any(p.search(text) for p in pats):
                mentioned = True
                if any(c in text for c in TAP_CALLS):
                    status = "tapped"
                    break
        if status != "tapped" and mentioned:
            status = "rendered"
        rows.append((path, hits, status))
    return rows


def selfcheck():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)

        def write(rel, text):
            f = root / rel
            f.parent.mkdir(parents=True, exist_ok=True)
            f.write_text(text, encoding="utf-8")

        pres = "zad_flutter/lib/feature/presentation/"
        write(pres + "tapped_screen.dart", "class TappedScreen {\n  void f() => onTap: () {};\n}\n")
        write(pres + "rendered_screen.dart", "class RenderedScreen {\n  Widget b() => ElevatedButton(onPressed: () {});\n}\n")
        write(pres + "untested_screen.dart", "class UntestedScreen {\n  Widget b() => TextField(onChanged: (v) {});\n}\n")
        write(pres + "no_handler.dart", "class NoHandler {\n  Widget b() => const Text('hi');\n}\n")
        write(pres + "private_sheet.dart",
              "Future<List<String>?> showPrivateSheet(BuildContext c) async => null;\n"
              "class _Sheet {\n  Widget b() => TextButton(onPressed: () {});\n}\n")
        write("zad_flutter/test/private_sheet_test.dart",
              "void main() { testWidgets('p', (t) async { showPrivateSheet(c); await t.tap(find.text('x')); }); }\n")
        write("zad_flutter/test/tapped_test.dart",
              "void main() { testWidgets('t', (t) async { await t.tap(find.byType(TappedScreen)); }); }\n")
        write("zad_flutter/test/rendered_test.dart",
              "void main() { testWidgets('r', (t) async { await t.pumpWidget(const RenderedScreen()); }); }\n")
        write("zad_flutter/integration_test/no_handler_test.dart",
              "void main() { testWidgets('n', (t) async { await t.tap(find.byType(NoHandler)); }); }\n")

        got = {Path(p).name: (h, s) for p, h, s in classify(root)}
        expected = {
            "tapped_screen.dart": (1, "tapped"),
            "rendered_screen.dart": (1, "rendered"),
            "untested_screen.dart": (1, "untested"),
            "private_sheet.dart": (1, "tapped"),
        }
        if got != expected:
            print("selfcheck failed: got %r expected %r" % (got, expected), file=sys.stderr)
            return 1
    print("selfcheck ok")
    return 0


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--json", action="store_true", help="print one JSON object")
    ap.add_argument("--selfcheck", action="store_true", help="run built-in classifier checks")
    args = ap.parse_args(argv)
    if args.selfcheck:
        return selfcheck()

    rows = classify(default_root())
    tapped = [r for r in rows if r[2] == "tapped"]
    rendered = [r for r in rows if r[2] == "rendered"]
    untested = [r for r in rows if r[2] == "untested"]

    if args.json:
        print(json.dumps({
            "screens": len(rows),
            "tapped": len(tapped),
            "rendered": len(rendered),
            "untested": len(untested),
            "untested_files": [{"path": p, "hits": h} for p, h, _ in untested],
            "rendered_files": [{"path": p, "hits": h} for p, h, _ in rendered],
        }, ensure_ascii=False, indent=2))
        return 0

    print(f"screens={len(rows)} tapped={len(tapped)} rendered={len(rendered)} untested={len(untested)}")
    print("## untested")
    for p, h, _ in untested:
        print(f"{p}\t{h}")
    print("## rendered")
    for p, h, _ in rendered:
        print(f"{p}\t{h}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
