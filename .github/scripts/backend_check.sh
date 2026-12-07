#!/usr/bin/env bash
# Runs inside android-emulator-runner (cwd: zad_flutter). Read-only walk of the
# main screens against the real backend with the QA account.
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
} > diag-backend/summary.md
cat diag-backend/summary.md
[ -n "$GITHUB_STEP_SUMMARY" ] && cat diag-backend/summary.md >> "$GITHUB_STEP_SUMMARY"
pkill -f "adb logcat" || true
exit $code
