#!/usr/bin/env bash
# Runs inside android-emulator-runner (cwd: zad_flutter). Read-only walk of the
# main screens against the real backend with the QA account, then the button
# walk (ZADBUTTON lines: it presses safe buttons and reports dead or broken
# ones; it reports, it never gates).
# The four values arrive as environment variables (GitHub Secrets). They go to
# the app through a temporary --dart-define-from-file, never on the command
# line, and nothing here echoes them.
mkdir -p screenshots-backend diag-backend
defs=$(mktemp)
trap 'rm -f "$defs"' EXIT
python3 - "$defs" <<'PY'
import json, os, sys
json.dump({k: os.environ[k] for k in
           ("ZAD_QA_URL", "ZAD_QA_KEY", "ZAD_QA_EMAIL", "ZAD_QA_PW")},
          open(sys.argv[1], "w"))
PY

adb logcat -c || true
adb logcat -v raw -s flutter:I > diag-backend/flutter-log.txt 2>&1 &
adb logcat -v raw -s flutter:I | while IFS= read -r line; do
  case "$line" in
    ZADSHOT\|*)
      name=$(printf '%s' "${line#ZADSHOT|}" | tr -cd 'A-Za-z0-9_-')
      adb exec-out screencap -p < /dev/null > "screenshots-backend/$name.png"
      echo "shot $name"
      ;;
  esac
done &

flutter drive \
  --no-enable-impeller \
  --dart-define-from-file="$defs" \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/backend_check_test.dart
code=$?
echo "flutter drive exit=$code"
sleep 2
grep -a '^ZADBACKEND|' diag-backend/flutter-log.txt | sort -u > diag-backend/results.txt || true
grep -a '^ZADBUTTON|' diag-backend/flutter-log.txt | sort -u > diag-backend/buttons.txt || true
{
  echo "# Emulator backend check"
  if grep -q '|SKIPPED|' diag-backend/results.txt; then
    echo "Skipped: no ZAD_QA secrets."
  else
    echo "| screen | result | note |"
    echo "|---|---|---|"
    while IFS='|' read -r _ status name reason; do
      echo "| $name | $status | $reason |"
    done < diag-backend/results.txt
    echo
    echo "flutter drive exit code: $code"
  fi
  if [ -s diag-backend/buttons.txt ]; then
    echo
    echo "## Button walk"
    for st in OK DEAD ERROR OVERFLOW SKIPPED; do
      n=$(grep -ac "^ZADBUTTON|$st|" diag-backend/buttons.txt || true)
      printf '%s=%s  ' "$st" "${n:-0}"
    done
    echo
    grep -a '^ZADBUTTON|TOTAL|' diag-backend/buttons.txt || true
    echo
    echo "Not OK (the walk reports, it does not fail the job):"
    echo
    echo "| status | screen | button | note |"
    echo "|---|---|---|---|"
    grep -av '^ZADBUTTON|\(OK\|TOTAL\)|' diag-backend/buttons.txt | sort -t'|' -k2,2 -k3,3 |
      while IFS='|' read -r _ status screen label note; do
        echo "| $status | $screen | $label | $note |"
      done
  fi
} > diag-backend/summary.md
cat diag-backend/summary.md
[ -n "$GITHUB_STEP_SUMMARY" ] && cat diag-backend/summary.md >> "$GITHUB_STEP_SUMMARY"
pkill -f "adb logcat" || true
exit $code
