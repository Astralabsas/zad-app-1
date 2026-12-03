#!/usr/bin/env bash
# Runs inside android-emulator-runner (cwd: zad_flutter).
mkdir -p screenshots diag
adb logcat -v time > diag/logcat.txt 2>&1 &
flutter drive \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/visual_check_test.dart
code=$?
echo "flutter drive exit=$code"
pgrep -af qemu-system || echo "emulator process is gone"
sudo dmesg | grep -iE "segfault|out of memory|oom-kill|qemu|general protection|trap" | tail -30
exit $code
