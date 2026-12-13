// asMoney keeps three decimals (fils, 1.7), half rounds up like Java's
// Math.round (floor(x + 0.5)); asMoneyIn rounds to the currency's own decimals.

import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/money/money.dart';

void main() {
  group('asMoney keeps fils and rounds half up at the third decimal', () {
    const cases = <(double, double)>[
      (0, 0),
      (10, 10),
      (2.345, 2.345),
      (350.125, 350.125),
      (10.9994, 10.999),
      (10.9996, 11),
      (0.0005, 0.001),
      (99.9999, 100),
      (1234.5678, 1234.568),
      (-2.345, -2.345),
      (-2.5, -2.5),
    ];
    for (final (input, want) in cases) {
      test('$input → $want', () => expect(input.asMoney, want));
    }
  });

  test('half rounds up, not away from zero, where Dart disagrees', () {
    expect((-0.0005).asMoney, 0.0);
    expect((-0.0005 * 1000).round() / 1000, -0.001);
  });

  test('is idempotent', () {
    for (final v in <double>[0, 2.35, 10.99, 350.125, -2.35]) {
      expect(v.asMoney.asMoney, v.asMoney);
    }
  });

  test('moneyDecimals: fils currencies 3, others 2, unknown 3', () {
    for (final c in ['KWD', 'bhd', 'OMR', 'JOD', 'TND', 'IQD', 'LYD']) {
      expect(moneyDecimals(c), 3, reason: c);
    }
    for (final c in ['EGP', 'SAR', 'AED', 'USD']) {
      expect(moneyDecimals(c), 2, reason: c);
    }
    expect(moneyDecimals(null), 3);
  });

  test('350.125 KWD round trips; 10.005 EGP rounds to 10.01', () {
    expect(350.125.asMoneyIn('KWD'), 350.125);
    expect(formatMoney(350.125.asMoneyIn('KWD'), 'KWD'), '350.125');
    expect(10.005.asMoneyIn('EGP'), 10.01);
    expect(formatMoney(10.005.asMoneyIn('EGP'), 'EGP'), '10.01');
    expect(formatMoney(10.5, 'EGP'), '10.5');
    expect(formatMoney(1234.5, 'KWD'), '1,234.5');
  });
}
