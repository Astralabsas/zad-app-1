// The Amazon suggestion: agree, buy (button or card), stop, and the search
// when nothing matched.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/affiliate/presentation/affiliate_suggestion.dart';
import 'package:zad/shared/affiliate/application/affiliate_match_controller.dart';
import 'package:zad/shared/affiliate/data/affiliate_repository.dart';
import 'package:zad/shared/affiliate/domain/affiliate.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/market/application/shown_currency.dart';

import '../../../support/fake_url_launcher.dart';
import '../../../support/fonts.dart';
import '../../../support/quiet_household.dart';
import '../../../support/tap_app.dart';

class _Match extends AffiliateMatchController {
  new(this.start);
  final AffiliateMatchView start;

  @override
  AffiliateMatchView build() => start;
}

void main() {
  setUpAll(loadZadFonts);
  final l = lookupZadL10n(const Locale('ar'));
  final product = kDefaultAffiliateProducts.first;

  Future<ProviderContainer> pump(
    WidgetTester tester,
    AffiliateMatchView view, {
    List<String>? amazon,
    List<String>? clicks,
  }) async {
    await pumpTapApp(
      tester,
      const Scaffold(
        body: SingleChildScrollView(child: AffiliateSuggestionSection()),
      ),
      overrides: [
        ...quietOrbOverrides,
        supabaseClientProvider.overrideWithValue(quietSupabase),
        amazonStoreAvailableProvider.overrideWithValue(true),
        accountCountryProvider.overrideWithValue('EG'),
        shownCurrencyProvider.overrideWithValue('ج.م'),
        affiliateMatchProvider.overrideWith(() => _Match(view)),
        affiliateProductsProvider.overrideWith(
          (ref) async => <AffiliateProduct>[product],
        ),
        affiliateClickCountProvider.overrideWith((ref) async => 2),
        amazonOpenerProvider.overrideWithValue((u) async => amazon?.add('$u')),
        amazonClickLoggerProvider.overrideWithValue(
          (s) async => clicks?.add(s),
        ),
      ],
    );
    return ProviderScope.containerOf(
      tester.element(find.byType(AffiliateSuggestionSection)),
    );
  }

  testWidgets('agreeing turns suggestions on', (tester) async {
    final container = await pump(
      tester,
      const AffiliateMatchView(recentlyPurchased: 'زيت'),
    );
    await tester.tap(find.text(l.affStart));
    await tester.pumpAndSettle();
    expect(container.read(affiliateMatchProvider).consent, isTrue);
  });

  testWidgets('«إيقاف» turns them off again', (tester) async {
    final container = await pump(
      tester,
      AffiliateMatchView(
        recentlyPurchased: 'زيت',
        consent: true,
        matchedId: product.id,
        searched: true,
      ),
    );
    await tester.ensureVisible(find.text(l.affStop));
    await tester.tap(find.text(l.affStop));
    await tester.pumpAndSettle();
    expect(container.read(affiliateMatchProvider).consent, isFalse);
    expect(find.text(l.affStart), findsOneWidget);
  });

  for (final onButton in <bool>[true, false]) {
    testWidgets('buying opens the tagged product (button: $onButton)', (
      tester,
    ) async {
      final launcher = fakeUrlLauncher();
      // No Amazon app on this phone.
      const channel = MethodChannel('zad/amazon_app');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (_) async => false,
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
      await pump(
        tester,
        AffiliateMatchView(
          recentlyPurchased: 'زيت',
          consent: true,
          matchedId: product.id,
          searched: true,
        ),
      );
      // The click row is a real request to a closed port; it needs real time.
      await tester.runAsync(() async {
        await tester.tap(find.text(onButton ? l.affBuy : product.nameAr));
        for (var i = 0; i < 50 && launcher.launched.isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
          await tester.pump();
        }
      });
      expect(launcher.launched, <(String, PreferredLaunchMode)>[
        (affiliateUrl(product, 'EG'), PreferredLaunchMode.inAppBrowserView),
      ]);
    });
  }

  testWidgets('no match: the search opens a tagged Amazon search', (
    tester,
  ) async {
    final amazon = <String>[];
    final clicks = <String>[];
    await pump(
      tester,
      const AffiliateMatchView(
        recentlyPurchased: 'زيت',
        consent: true,
        searched: true,
      ),
      amazon: amazon,
      clicks: clicks,
    );
    await tester.tap(find.text(l.affSearch));
    await tester.pump();
    expect(amazon, <String>[amazonSuggestUrl('زيت', 'EG')]);
    expect(clicks, <String>['shopping_search']);
  });
}
