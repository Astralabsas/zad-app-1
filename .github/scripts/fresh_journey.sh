#!/usr/bin/env bash
# Runs inside android-emulator-runner (cwd: zad_flutter). Two NEW accounts on
# @zad-qa.invalid per run (owner approved 21/12): sign-up, family, the
# «محتاجين لبن» errand, with a picture of every screen. Reports, never gates.
# Only ZAD_QA_URL and ZAD_QA_KEY arrive (env, GitHub Secrets); they go to the
# app through a temporary --dart-define-from-file and nothing here echoes them.
mkdir -p screenshots-fresh diag-fresh
defs=$(mktemp)
shot_fifo=$(mktemp -u)
mkfifo "$shot_fifo"
logcat_pid=""
logcat_shot_pid=""
watcher_pid=""
grant_pid=""

stop_bg() {
  for pid in "$logcat_shot_pid" "$logcat_pid" "$watcher_pid" "$grant_pid"; do
    [ -n "$pid" ] && kill "$pid" 2>/dev/null || true
  done
  pkill -f "adb logcat" 2>/dev/null || true
  for pid in "$logcat_shot_pid" "$logcat_pid" "$watcher_pid" "$grant_pid"; do
    [ -n "$pid" ] && wait "$pid" 2>/dev/null || true
  done
  logcat_pid=""
  logcat_shot_pid=""
  watcher_pid=""
  grant_pid=""
}

cleanup() {
  stop_bg
  rm -f "$defs" "$shot_fifo"
}
trap cleanup EXIT INT TERM

python3 - "$defs" <<'PY'
import json, os, sys
d = {k: os.environ[k] for k in ("ZAD_QA_URL", "ZAD_QA_KEY")}
d["ZAD_RUN_ID"] = os.environ.get("GITHUB_RUN_ID", "")
# The app's own chat client reads SUPABASE_URL (ZadEnv); without it the turn
# fails before any request ("No host specified in URI", run 51168088022).
d["SUPABASE_URL"], d["SUPABASE_ANON_KEY"] = d["ZAD_QA_URL"], d["ZAD_QA_KEY"]
json.dump(d, open(sys.argv[1], "w"))
PY

adb logcat -c || true
adb logcat -v raw -s flutter:I </dev/null > diag-fresh/flutter-log.txt 2>&1 &
logcat_pid=$!
adb logcat -v raw -s flutter:I </dev/null > "$shot_fifo" 2>/dev/null &
logcat_shot_pid=$!
while IFS= read -r line; do
  case "$line" in
    ZADSHOT\|*)
      name=$(printf '%s' "${line#ZADSHOT|}" | tr -cd 'A-Za-z0-9_-')
      if [ -n "$name" ]; then
        timeout 10 adb exec-out screencap -p </dev/null > "screenshots-fresh/$name.png" || true
        echo "shot $name"
      fi
      ;;
  esac
done < "$shot_fifo" &
watcher_pid=$!

# A permission dialog would hang the walk. flutter drive installs the app
# later, so keep trying until both grants land.
pkg=com.aistudio.zad.wrtqvx
(
  until adb shell pm grant "$pkg" android.permission.RECORD_AUDIO </dev/null >/dev/null 2>&1 &&
    adb shell pm grant "$pkg" android.permission.CAMERA </dev/null >/dev/null 2>&1; do
    sleep 3
  done
) &
grant_pid=$!

timeout --signal=TERM --kill-after=30s 33m flutter drive \
  --no-enable-impeller \
  --dart-define-from-file="$defs" \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/fresh_journey_test.dart
code=$?
echo "flutter drive exit=$code"
sleep 2
stop_bg
grep -a '^ZADFRESH|' diag-fresh/flutter-log.txt > diag-fresh/results.txt || true
pass=$(grep -ac '^ZADFRESH|[^|]*|PASS|' diag-fresh/results.txt || true)
fail=$(grep -ac '^ZADFRESH|[^|]*|FAIL|' diag-fresh/results.txt || true)
{
  echo "# Fresh-accounts journey"
  if grep -q '|SKIPPED|' diag-fresh/results.txt; then
    echo "Skipped: no ZAD_QA secrets."
  else
    echo "PASS=${pass:-0} FAIL=${fail:-0} (flutter drive exit code: $code)"
    echo
    echo "| step | result | detail |"
    echo "|---|---|---|"
    while IFS='|' read -r _ step status detail; do
      echo "| $step | $status | $detail |"
    done < diag-fresh/results.txt
  fi
} > diag-fresh/summary.md
cat diag-fresh/summary.md
[ -n "$GITHUB_STEP_SUMMARY" ] && cat diag-fresh/summary.md >> "$GITHUB_STEP_SUMMARY"
exit $code
