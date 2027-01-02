// The travel banner on home («شكلك في X — أحوّل لـ Y؟»): the switch button
// moves the account to the suggested market, the close button only hides the
// banner, and a dismissed country stays dismissed on this device.

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/home/presentation/travel_banner.dart';
import 'package:zad/shared/market/application/market_gate_controller.dart';
import 'package:zad/shared/market/domain/market.dart';
import 'package:zad/shared/settings/application/settings_controller.dart';

import '../../../support/quiet_household.dart';
import '../../../support/tap_app.dart';

final ZadL10n _l = lookupZadL10n(const Locale('ar'));

/// Every market the switch chose in the running test.
final List<Market> _chosen = <Market>[];

/// Records the choice; the real one saves it to the server.
class _Gate extends MarketGateController {
  @override
  MarketGate build() => MarketGate.chosen;

  @override
  Future<void> choose(Market market) async => _chosen.add(market);
}

/// No settings loaded: the switch then needs no conversion.
class _Settings extends SettingsController {
  @override
  SettingsView build() => const SettingsView();
}

void main() {
  late Box<String> device;
  late List<Override> overrides;

  setUp(() async {
    _chosen.clear();
    Hive.init('unused');
    Future<Box<String>> open(String name) =>
        Hive.openBox<String>(name, bytes: Uint8List(0));
    device = await open('device');
    final store = ZadLocalStore(
      outbox: await open('outbox'),
      transactions: await open('transactions'),
      documents: await open('documents'),
      chat: await open('chat'),
      inventory: await open('inventory'),
      shopping: await open('shopping'),
      pharmacy: await open('pharmacy'),
      subscriptions: await open('subscriptions'),
      device: device,
    );
    overrides = <Override>[
      localStoreProvider.overrideWithValue(store),
      supabaseClientProvider.overrideWithValue(quietSupabase),
      // The phone is in Saudi Arabia; the account is on no market yet.
      bannerCountryProvider.overrideWith((ref) async => 'SA'),
      travelReportProvider.overrideWith((ref) async {}),
      marketGateProvider.overrideWith(_Gate.new),
      settingsControllerProvider.overrideWith(_Settings.new),
    ];
  });

  tearDown(() async {
    await Hive.close();
  });

  testWidgets('the switch button moves the account to the suggested market '
      'and hides the banner', (tester) async {
    await pumpTapApp(
      tester,
      const Scaffold(body: TravelBannerSlot()),
      overrides: overrides,
    );
    await tester.tap(find.widgetWithText(TextButton, _l.travelSwitchButton));
    await tester.pumpAndSettle();

    expect(_chosen.map((m) => m.country), <String>['SA']);
    expect(
      find.widgetWithText(TextButton, _l.travelSwitchButton),
      findsNothing,
    );
    expect(device.get('dismissed_travel_country'), 'SA');
  });

  testWidgets('the close button hides the banner without changing the market', (
    tester,
  ) async {
    await pumpTapApp(
      tester,
      const Scaffold(body: TravelBannerSlot()),
      overrides: overrides,
    );
    await tester.tap(find.byTooltip(_l.commonDismiss));
    await tester.pumpAndSettle();

    expect(_chosen, isEmpty);
    expect(
      find.widgetWithText(TextButton, _l.travelSwitchButton),
      findsNothing,
    );
    expect(device.get('dismissed_travel_country'), 'SA');
  });

  testWidgets('a dismissed country stays hidden after a restart', (
    tester,
  ) async {
    await pumpTapApp(
      tester,
      const Scaffold(body: TravelBannerSlot()),
      overrides: overrides,
    );
    await tester.tap(find.byTooltip(_l.commonDismiss));
    await tester.pumpAndSettle();

    await tester.pumpWidget(const SizedBox());
    await pumpTapApp(
      tester,
      const Scaffold(body: TravelBannerSlot()),
      overrides: overrides,
    );
    expect(
      find.widgetWithText(TextButton, _l.travelSwitchButton),
      findsNothing,
    );
  });
}
