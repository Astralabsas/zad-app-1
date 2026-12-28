#!/usr/bin/env bash
# Runs inside android-emulator-runner (cwd: zad_flutter). Schedules the real
# alarm a few seconds ahead and fails when it does not ring. No secrets.
mkdir -p diag-alarm
# On a first boot Android keeps every notification silent until the set-up
# wizard has touched this flag once; the emulator has no wizard to do it.
adb shell cmd statusbar send-disable-flag notification-alerts
adb shell cmd statusbar send-disable-flag none
adb shell dumpsys notification | grep mDisableNotificationEffects
adb logcat -c || true
adb logcat -v time </dev/null > diag-alarm/logcat.txt 2>&1 &
logcat_pid=$!
# While it rings, sample the players: the alarm must really be playing.
(
  until grep -q 'ZADALARM|ringing' diag-alarm/logcat.txt; do sleep 1; done
  for _ in 1 2 3 4 5 6; do
    adb shell dumpsys audio </dev/null >> diag-alarm/dumpsys-audio.txt
    sleep 1
  done
) &
dumpsys_pid=$!
timeout --signal=TERM --kill-after=30s 15m flutter drive \
  --no-enable-impeller \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/alarm_ring_test.dart
code=$?
echo "flutter drive exit=$code"
sleep 2
kill "$logcat_pid" "$dumpsys_pid" 2>/dev/null || true
grep -ao 'ZADALARM|.*' diag-alarm/logcat.txt > diag-alarm/results.txt || true
player=$(grep -a 'state:started' diag-alarm/dumpsys-audio.txt 2>/dev/null | grep -a -m1 'USAGE_ALARM')
if [ -n "$player" ]; then
  echo "ZADALARM|player|$player" >> diag-alarm/results.txt
else
  echo "ZADALARM|player|no started player with USAGE_ALARM" >> diag-alarm/results.txt
  [ "$code" -eq 0 ] && code=1
fi
cat diag-alarm/results.txt
[ -n "$GITHUB_STEP_SUMMARY" ] && {
  echo "# Alarm ring check (flutter drive exit code: $code)"
  cat diag-alarm/results.txt
} >> "$GITHUB_STEP_SUMMARY"
exit $code
