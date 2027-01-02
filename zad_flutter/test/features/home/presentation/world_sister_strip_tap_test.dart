// A sister tab leaves the world page and opens the sister section.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/home/presentation/world_sister_strip.dart';
import 'package:zad/shared/navigation/zad_slots.dart';
import 'package:zad/shared/worlds/world_tabs.dart';
import 'package:zad/shared/worlds/zad_world.dart';

import '../../../support/fonts.dart';
import '../../../support/quiet_household.dart';
import '../../../support/tap_app.dart';

void main() {
  setUpAll(loadZadFonts);

  testWidgets('the sister tab leaves the page and opens the chef page', (
    tester,
  ) async {
    // The chef page reads the server through RecipesView; a marker stands in.
    ZadSlots.recipesView = () =>
        const SizedBox.expand(key: Key('chef-page-body'));
    await pumpTapApp(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) =>
                    const Scaffold(body: WorldSisterStrip(world: ZadWorld.inv)),
              ),
            ),
            child: const Text('open world'),
          ),
        ),
      ),
      overrides: quietHouseholdOverrides,
    );
    await tester.tap(find.text('open world'));
    await tester.pumpAndSettle();

    final chefLabel = ZadWorld.chef.label(
      tester.element(find.byType(Scaffold).last).l10n,
    );
    final chefTab = find.byWidgetPredicate(
      (w) => w is ZadWorldTab && w.label == chefLabel,
    );
    expect(chefTab, findsOneWidget);
    expect(find.byKey(const Key('chef-page-body')), findsNothing);

    await tester.tap(chefTab);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('chef-page-body')), findsOneWidget);
    expect(find.byType(WorldSisterStrip), findsNothing);
  });
}
