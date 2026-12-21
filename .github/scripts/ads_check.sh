#!/usr/bin/env bash
# Runs inside android-emulator-runner (cwd: zad_flutter). Loads one Google TEST
# ad of every AdMob format; reports PASS/FAIL per type, never gates. No secrets.
mkdir -p diag-ads
adb logcat -c || true
adb logcat -v raw -s flutter:I </dev/null > diag-ads/flutter-log.txt 2>&1 &
logcat_pid=$!
timeout --signal=TERM --kill-after=30s 10m flutter drive \
  --no-enable-impeller \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/ads_load_test.dart
code=$?
echo "flutter drive exit=$code"
sleep 2
kill "$logcat_pid" 2>/dev/null || true
grep -a '^ZADADS|' diag-ads/flutter-log.txt > diag-ads/results.txt || true
{
  echo "# AdMob test-ad load check"
  echo "(flutter drive exit code: $code)"
  echo
  echo "| ad type | result | detail |"
  echo "|---|---|---|"
  while IFS='|' read -r _ type status detail; do
    echo "| $type | $status | $detail |"
  done < diag-ads/results.txt
  [ -s diag-ads/results.txt ] || echo "| (none) | FAIL | no ZADADS lines in the log |"
} > diag-ads/summary.md
cat diag-ads/summary.md
[ -n "$GITHUB_STEP_SUMMARY" ] && cat diag-ads/summary.md >> "$GITHUB_STEP_SUMMARY"
exit 0
