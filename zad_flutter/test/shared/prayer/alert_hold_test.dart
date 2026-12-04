import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/prayer/domain/fasting.dart';

void main() {
  test('the window takes the earliest Fajr down and the latest Maghrib up', () {
    final window = alertHoldWindow(<({int fajr, int maghrib})>[
      (fajr: 4 * 60 + 52, maghrib: 17 * 60 + 59),
      (fajr: 4 * 60 + 50, maghrib: 18 * 60 + 1),
    ]);
    expect(window, (from: 4 * 60 + 45, to: 18 * 60 + 15));
  });

  test('no fasting day, no window', () {
    expect(alertHoldWindow(const <({int fajr, int maghrib})>[]), isNull);
  });
}
