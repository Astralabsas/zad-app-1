// E25 home polish: the empty deals bar and the empty «جنبك» row are picture
// cards with the same words and the same tap, fitting 360dp at text x1.3.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_sheet_hero.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/nearby/data/nearby_repository.dart';
import 'package:zad/features/nearby/presentation/home_deals_carousel.dart';
import 'package:zad/features/nearby/presentation/home_nearby_stores.dart';
import 'package:zad/shared/affiliate/data/affiliate_repository.dart';
import 'package:zad/shared/affiliate/domain/affiliate.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/navigation/zad_screens.dart';

import '../../support/fonts.dart';
import '../../support/quiet_household.dart';

class _Nearby implements NearbyRepository {
  @override
  NearbySnapshot? cached() => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(loadZadFonts);

  for (final code in <String>['ar', 'en']) {
    testWidgets('$code: both empty bars are drawn and open their screens', (
      tester,
    ) async {
      var deals = 0;
      var shops = 0;
      var places = 0;
      ZadScreens.showOffersScreen = (_) async => deals++;
      ZadScreens.showNearbyStores = (_) async => shops++;
      ZadScreens.showMyPlaces = (_) async => places++;
      tester.view
        ..physicalSize = const Size(360, 640)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            supabaseClientProvider.overrideWithValue(quietSupabase),
            accountCountryProvider.overrideWithValue(null),
            affiliateProductsProvider.overrideWith(
              (ref) async => const <AffiliateProduct>[],
            ),
            nearbyRepositoryProvider.overrideWithValue(_Nearby()),
          ],
          child: MaterialApp(
            theme: ZadTheme.light(),
            locale: Locale(code),
            localizationsDelegates: ZadL10n.localizationsDelegates,
            supportedLocales: ZadL10n.supportedLocales,
            builder: (context, app) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(1.3)),
              child: app!,
            ),
            home: const Scaffold(
              body: SingleChildScrollView(
                padding: EdgeInsets.all(16),
                child: Column(
                  children: <Widget>[HomeDealsCarousel(), HomeNearbyStores()],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final l10n = tester.element(find.byType(HomeNearbyStores)).l10n;
      expect(tester.takeException(), isNull);
      expect(find.byType(ZadHeroArt), findsNWidgets(2));

      // A tap on the drawing counts like a tap on the words.
      await tester.ensureVisible(find.byType(ZadHeroArt).first);
      await tester.tapAt(tester.getCenter(find.byType(ZadHeroArt).first));
      expect(deals, 1);
      await tester.ensureVisible(find.text(l10n.homeDealsSearching));
      await tester.tap(find.text(l10n.homeDealsSearching));
      expect(deals, 2);
      await tester.ensureVisible(find.text(l10n.homeNearbyFind));
      await tester.tap(find.text(l10n.homeNearbyFind));
      expect(shops, 1);
      await tester.tap(find.text(l10n.homeNearbySeeAll));
      expect(places, 1);
    });
  }
}
