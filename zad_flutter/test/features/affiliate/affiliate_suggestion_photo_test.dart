// The shopping list's Amazon suggestion with no Amazon photo: an unverified
// product opens as a search, so it shows the item's own photo.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/features/affiliate/presentation/affiliate_suggestion.dart';
import 'package:zad/shared/affiliate/application/affiliate_match_controller.dart';
import 'package:zad/shared/affiliate/data/affiliate_repository.dart';
import 'package:zad/shared/affiliate/domain/affiliate.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/inventory/data/item_images.dart';
import 'package:zad/shared/inventory/presentation/item_photo.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';

import '../../support/quiet_household.dart';

class _Matched extends AffiliateMatchController {
  @override
  AffiliateMatchView build() => const AffiliateMatchView(
    recentlyPurchased: 'زيت',
    consent: true,
    searched: true,
    matchedId: 'p',
  );
}

class _Budget extends BudgetController {
  @override
  BudgetView build() => const BudgetView();
}

class _Images extends ItemImages {
  final List<String> asked = <String>[];
  @override
  Map<String, String?> build() => const <String, String?>{};
  @override
  void want(String name) => asked.add(name);
}

void main() {
  testWidgets('no Amazon photo: the item photo is asked for', (tester) async {
    ZadItemPhoto.loops = false;
    addTearDown(() => ZadItemPhoto.loops = true);
    final images = _Images();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...quietHouseholdOverrides,
          accountCountryProvider.overrideWithValue('EG'),
          budgetControllerProvider.overrideWith(_Budget.new),
          affiliateMatchProvider.overrideWith(_Matched.new),
          affiliateProductsProvider.overrideWith(
            (ref) async => <AffiliateProduct>[
              (
                id: 'p',
                nameAr: 'زيت زيتون',
                asin: null,
                asinVerified: false,
                imageUrl: null,
                averagePriceSar: 0,
                isActive: true,
                keywords: const <String>[],
                priceCheckedAt: null,
              ),
            ],
          ),
          affiliateClickCountProvider.overrideWith((ref) async => 0),
          itemImagesProvider.overrideWith(() => images),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: SingleChildScrollView(child: AffiliateSuggestionSection()),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(ZadItemPhoto), findsOneWidget);
    expect(images.asked, contains('زيت زيتون'));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
