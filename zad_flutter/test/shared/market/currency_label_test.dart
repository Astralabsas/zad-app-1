import 'package:flutter_test/flutter_test.dart';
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
}
