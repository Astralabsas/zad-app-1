// Home's shop section: each tab opens its own page, and only that page shows.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/home/presentation/home_amazon_strip.dart';
import 'package:zad/features/home/presentation/home_picks_strip.dart';
import 'package:zad/features/home/presentation/home_shein_strip.dart';
import 'package:zad/features/home/presentation/home_shop_block.dart';
import 'package:zad/features/home/presentation/home_shop_tabs.dart';
import 'package:zad/shared/affiliate/data/affiliate_repository.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/navigation/zad_slots.dart';
import 'package:zad/shared/worlds/world_tabs.dart';

import '../../../support/fonts.dart';
import '../../../support/quiet_household.dart';
import '../../../support/tap_app.dart';

void main() {
  late Directory dir;
  late ZadLocalStore store;

  setUpAll(loadZadFonts);

  // Opened here, not inside testWidgets: a Hive write under the fake clock
  // never completes.
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zad_shop_tabs_hive');
    Hive.init(dir.path);
    store = await ZadLocalStore.open();
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  testWidgets('each tab opens its own page', (tester) async {
    final l = lookupZadL10n(const Locale('ar'));
    ZadSlots.homeDealsCarousel = ({occasion}) => const Text('deals-page');

    await pumpTapApp(
      tester,
      const Scaffold(body: SingleChildScrollView(child: HomeShopTabs())),
      overrides: [
        ...quietHouseholdOverrides,
        localStoreProvider.overrideWithValue(store),
        isChildRoleProvider.overrideWithValue(false),
        amazonStoreAvailableProvider.overrideWithValue(true),
        amazonHintsCallProvider.overrideWithValue(() async => null),
        sheinPicksProvider.overrideWith(
          (ref) async => const <SheinPick>[
            SheinPick(
              id: 's1',
              title: 'قميص',
              imageUrl: '',
              price: '100',
              currency: 'EGP',
              reason: '',
              webUrl: 'https://example.com/s1',
              appUrl: '',
            ),
          ],
        ),
        homePicksProvider.overrideWith(
          (ref) async => const <HomePick>[
            HomePick(url: 'https://example.com/p1', title: 'فكرة', summary: ''),
          ],
        ),
      ],
    );

    Finder tab(String label) => find.descendant(
      of: find.byType(ZadWorldTab),
      matching: find.text(label),
    );
    expect(tab(l.affAmazon), findsOneWidget);
    expect(tab(l.homeShopTabShein), findsOneWidget);
    expect(tab(l.homeShopTabDeals), findsOneWidget);
    expect(tab(l.homeShopTabPicks), findsOneWidget);

    await tester.tap(tab(l.affAmazon));
    await tester.pumpAndSettle();
    expect(find.byType(HomeShopBlock), findsOneWidget);
    expect(find.byType(HomeSheinStrip), findsNothing);
    expect(find.text('deals-page'), findsNothing);
    expect(find.byType(HomePicksStrip), findsNothing);

    await tester.tap(tab(l.homeShopTabShein));
    await tester.pumpAndSettle();
    expect(find.byType(HomeSheinStrip), findsOneWidget);
    expect(find.byType(HomeShopBlock), findsNothing);
    expect(find.text('deals-page'), findsNothing);

    await tester.tap(tab(l.homeShopTabDeals));
    await tester.pumpAndSettle();
    expect(find.text('deals-page'), findsOneWidget);
    expect(find.byType(HomeSheinStrip), findsNothing);
    expect(find.byType(HomePicksStrip), findsNothing);

    await tester.tap(tab(l.homeShopTabPicks));
    await tester.pumpAndSettle();
    expect(find.byType(HomePicksStrip), findsOneWidget);
    expect(find.text('deals-page'), findsNothing);
    expect(find.byType(HomeSheinStrip), findsNothing);
  });
}
