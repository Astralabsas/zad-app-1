// The catalogue's price is in riyals: an Egyptian account saw it labelled
// with its own currency (2026-12-07).

import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/affiliate/domain/affiliate.dart';

AffiliateProduct _product(double price) => (
  id: 'p',
  nameAr: 'زيت',
  asin: null,
  asinVerified: false,
  imageUrl: null,
  averagePriceSar: price,
  isActive: true,
  keywords: const <String>[],
  priceCheckedAt: null,
);

void main() {
  test('the riyal price is shown to a Saudi account only', () {
    expect(showsCatalogPrice(_product(45), 'SA'), isTrue);
    expect(showsCatalogPrice(_product(45), 'EG'), isFalse);
    expect(showsCatalogPrice(_product(45), 'AE'), isFalse);
    expect(showsCatalogPrice(_product(45), null), isFalse);
  });

  test('no price, nothing to show', () {
    expect(showsCatalogPrice(_product(0), 'SA'), isFalse);
  });
}
