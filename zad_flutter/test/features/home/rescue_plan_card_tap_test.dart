// The rescue plan card: a tap on a deferred or uncovered payment opens its
// world screen; a payment to pay now does not.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/home/data/rescue_plan_remote.dart';
import 'package:zad/features/home/presentation/rescue_plan_card.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/worlds/zad_world.dart';

const _plan = RescuePlan(
  payNow: [(name: 'دوا', amount: 600)],
  defer: [(name: 'نادي', amount: 700)],
  uncovered: [(name: 'إيجار', amount: 9000)],
  shortfall: 9000,
);

void main() {
  testWidgets('a deferred payment opens its world screen, pay-now does not', (
    tester,
  ) async {
    final original = ZadScreens.worldScreen;
    addTearDown(() => ZadScreens.worldScreen = original);
    final worlds = <ZadWorld>[];
    var opened = 0;
    ZadScreens.worldScreen = (world) {
      worlds.add(world);
      return (context) async => opened++;
    };

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          rescuePlanProvider.overrideWith((ref) async => _plan),
        ],
        child: const MaterialApp(
          locale: Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: RescuePlanCard(currency: 'ج.م'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('دوا'));
    await tester.pump();
    expect(opened, 0);

    await tester.tap(find.text('نادي'));
    await tester.pumpAndSettle();
    expect(worlds, [ZadWorld.subs]);
    expect(opened, 1);

    await tester.tap(find.text('إيجار'));
    await tester.pumpAndSettle();
    expect(opened, 2);
  });
}
