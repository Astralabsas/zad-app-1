import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/affiliate/presentation/affiliate_product_card.dart';
import 'package:zad/shared/affiliate/domain/affiliate.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';

void main() {
  late ZadL10n l;
  setUpAll(() async => l = await ZadL10n.delegate.load(const Locale('ar')));

  testWidgets('the card and its buy button each open the product', (
    tester,
  ) async {
    var buys = 0;
    const AffiliateProduct product = (
      id: 'p1',
      nameAr: 'زيت زيتون',
      asin: null,
      asinVerified: false,
      imageUrl: null,
      averagePriceSar: 45,
      isActive: true,
      keywords: <String>[],
      priceCheckedAt: null,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [accountCountryProvider.overrideWithValue('EG')],
        child: MaterialApp(
          locale: const Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: Scaffold(
            body: AffiliateProductCard(product: product, onBuy: () => buys++),
          ),
        ),
      ),
    );

    await tester.tap(find.text(l.affBuyAmazon));
    await tester.pump();
    expect(buys, 1);

    await tester.tap(find.text('زيت زيتون'));
    await tester.pump();
    expect(buys, 2);
  });
}
