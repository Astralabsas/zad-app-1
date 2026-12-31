#!/usr/bin/env bash
# Runs inside android-emulator-runner (cwd: zad_flutter).
mkdir -p screenshots diag
shot_fifo=$(mktemp -u)
mkfifo "$shot_fifo"
logcat_pid=""
logcat_shot_pid=""
watcher_pid=""

stop_bg() {
  for pid in "$logcat_shot_pid" "$logcat_pid" "$watcher_pid"; do
    [ -n "$pid" ] && kill "$pid" 2>/dev/null || true
  done
  pkill -f "adb logcat" 2>/dev/null || true
  for pid in "$logcat_shot_pid" "$logcat_pid" "$watcher_pid"; do
    [ -n "$pid" ] && wait "$pid" 2>/dev/null || true
  done
  logcat_pid=""
  logcat_shot_pid=""
  watcher_pid=""
}

cleanup() {
  stop_bg
  rm -f "$shot_fifo"
}
trap cleanup EXIT INT TERM

adb shell settings put system haptic_feedback_enabled 1 || true
adb logcat -c || true
adb logcat -v time </dev/null > diag/logcat.txt 2>&1 &
logcat_pid=$!

# A screencap for every «ZADSHOT|name» the test prints.
adb logcat -v raw -s flutter:I </dev/null > "$shot_fifo" 2>/dev/null &
logcat_shot_pid=$!
while IFS= read -r line; do
  case "$line" in
    ZADSHOT\|*)
      name=$(printf '%s' "${line#ZADSHOT|}" | tr -cd 'A-Za-z0-9_-')
      if [ -n "$name" ]; then
        timeout 10 adb exec-out screencap -p </dev/null > "screenshots/$name.png" || true
        echo "shot $name"
      fi
      ;;
  esac
done < "$shot_fifo" &
watcher_pid=$!

# Skia, not Impeller: the emulator process itself used to die seconds into the
# test on the software GPU.
timeout --signal=TERM --kill-after=30s 32m flutter drive \
  --no-enable-impeller \
  --dart-define=ZAD_TOUR_LANG="${ZAD_TOUR_LANG:-ar}" \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/visual_check_test.dart
code=$?
echo "flutter drive exit=$code"
# What the phone was asked to vibrate while buttons were tapped.
adb shell dumpsys vibrator </dev/null > diag/vibrator.txt 2>&1 || true
sleep 1
stop_bg
grep -ao 'ZAD\(VISITED\|FINDING\|JOURNEY\|ARABIC\)|.*' diag/logcat.txt > diag/findings.txt || true
cat diag/findings.txt
echo "screenshots: $(ls screenshots | wc -l)"
pgrep -af qemu-system > /dev/null || echo "emulator process is gone"
sudo dmesg | grep -iE "segfault|out of memory|oom-kill|qemu|general protection|trap" | tail -30
exit $code
