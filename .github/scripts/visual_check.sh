#!/usr/bin/env bash
# Runs inside android-emulator-runner (cwd: zad_flutter).
mkdir -p screenshots diag
adb logcat -c || true
adb logcat -v time > diag/logcat.txt 2>&1 &
# A screencap for every «ZADSHOT|name» the test prints.
adb logcat -v raw -s flutter:I | while IFS= read -r line; do
  case "$line" in
    ZADSHOT\|*)
      name=$(printf '%s' "${line#ZADSHOT|}" | tr -cd 'A-Za-z0-9_-')
      adb exec-out screencap -p < /dev/null > "screenshots/$name.png"
      echo "shot $name"
      ;;
  esac
done &

# Skia, not Impeller: the emulator process itself used to die seconds into the
# test on the software GPU.
flutter drive \
  --no-enable-impeller \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/visual_check_test.dart
code=$?
echo "flutter drive exit=$code"
grep -ao 'ZAD\(VISITED\|FINDING\|JOURNEY\)|.*' diag/logcat.txt > diag/findings.txt || true
cat diag/findings.txt
echo "screenshots: $(ls screenshots | wc -l)"
pgrep -af qemu-system > /dev/null || echo "emulator process is gone"
sudo dmesg | grep -iE "segfault|out of memory|oom-kill|qemu|general protection|trap" | tail -30
# The readers hold the step's output open.
pkill -f "adb logcat" || true
exit $code
