#!/usr/bin/env bash
# Runs inside android-emulator-runner (cwd: zad_flutter). Schedules the real
# alarm a few seconds ahead and fails when it does not ring. No secrets.
mkdir -p diag-alarm
adb logcat -c || true
adb logcat -v time </dev/null > diag-alarm/logcat.txt 2>&1 &
logcat_pid=$!
timeout --signal=TERM --kill-after=30s 15m flutter drive \
  --no-enable-impeller \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/alarm_ring_test.dart
code=$?
echo "flutter drive exit=$code"
sleep 2
kill "$logcat_pid" 2>/dev/null || true
grep -ao 'ZADALARM|.*' diag-alarm/logcat.txt > diag-alarm/results.txt || true
cat diag-alarm/results.txt
[ -n "$GITHUB_STEP_SUMMARY" ] && {
  echo "# Alarm ring check (flutter drive exit code: $code)"
  cat diag-alarm/results.txt
} >> "$GITHUB_STEP_SUMMARY"
exit $code
