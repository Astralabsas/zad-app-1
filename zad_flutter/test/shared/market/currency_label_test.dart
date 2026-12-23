import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/money/money.dart';
import 'package:zad/shared/market/domain/market.dart';

void main() {
  test('Arabic copy writes the market symbol, not the ISO code', () {
    expect(currencyLabel('EGP', arabic: true), 'ج.م');
    expect(currencyLabel('sar', arabic: true), 'ر.س');
  });

  test('other languages and unknown currencies keep the code', () {
    expect(currencyLabel('EGP', arabic: false), 'EGP');
    expect(currencyLabel('XYZ', arabic: true), 'XYZ');
  });

  test('an amount keeps its decimals under the Arabic symbol', () {
    for (final market in kMarkets) {
      final code = market.currency;
      final symbol = currencyLabel(code, arabic: true);
      expect(moneyDecimals(symbol), moneyDecimals(code), reason: code);
      expect(
        formatMoney(1234.5678, symbol),
        formatMoney(1234.5678, code),
        reason: code,
      );
    }
    expect(moneyDecimals('EGP'), 2);
    expect(moneyDecimals('ج.م'), 2);
  });
}
