// Owner's phone, 2026-12-02: on «بيتي» a fixed scene and the «قربت تخلص»
// strip sat on top of the content, the chip row was cut at the edge and the
// chef chip was out of sight. This holds the page to a 360x640 phone at text
// scale 1.3: the content gets most of the screen, the strip is one line, and
// every chip, the chef's included, can be brought fully inside the screen.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/generated/zad_views.g.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/household/presentation/household_screen.dart';
import 'package:zad/shared/navigation/destinations.dart';
import 'package:zad/shared/navigation/zad_slots.dart';
import 'package:zad/shared/worlds/application/world_views.dart';

import '../../support/fonts.dart';
import '../../support/quiet_household.dart';

const ZadHouseView _view = ZadHouseView(
  lowStock: ViewNumber(value: 11, source: 'zad_inventory'),
  expiring7d: ViewNumber(value: 3, source: 'zad_inventory'),
  nextAppointment: ViewNextAppointment(title: 'دكتور الأسنان', startsAt: null),
);

Future<void> _pump(WidgetTester tester, HouseholdSection section) async {
  tester.view
    ..physicalSize = const Size(360, 640)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  const body = SizedBox.expand(key: Key('section-body'));
  ZadSlots.pantryView = ({shortagesFirst = false}) => body;
  ZadSlots.shoppingListView = () => body;
  ZadSlots.pharmacyView = () => body;
  ZadSlots.recipesView = () => body;
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ...quietOrbOverrides,
        houseViewProvider.overrideWith((ref) async => _view),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ZadTheme.light(),
        locale: const Locale('ar'),
        supportedLocales: ZadL10n.supportedLocales,
        localizationsDelegates: ZadL10n.localizationsDelegates,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.3)),
          child: child!,
        ),
        home: HouseholdScreen(initialSection: section, embedded: true),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

void main() {
  setUpAll(loadZadFonts);

  testWidgets('the content gets the screen, not a scene and a strip', (
    tester,
  ) async {
    await _pump(tester, HouseholdSection.pantry);
    expect(tester.takeException(), isNull);
    final body = tester.getRect(find.byKey(const Key('section-body')));
    expect(
      body.top,
      lessThanOrEqualTo(640 * 0.25),
      reason: 'the content starts in the top quarter of the phone',
    );
    expect(body.height, greaterThanOrEqualTo(640 * 0.7));
    final strip = tester.getRect(find.byKey(const Key('house-view-strip')));
    expect(strip.height, lessThanOrEqualTo(64), reason: 'one line, not rows');
  });

  testWidgets('every chip can be fully on screen and the chef is there', (
    tester,
  ) async {
    await _pump(tester, HouseholdSection.pantry);
    final l = tester.element(find.byType(HouseholdScreen)).l10n;
    for (final label in <String>[
      l.householdPantry,
      l.householdShopping,
      l.householdPharmacy,
      l.householdRecipes,
    ]) {
      final chip = find.widgetWithText(ChoiceChip, label);
      expect(chip, findsOneWidget, reason: '$label is in the row');
      tester.widget<ChoiceChip>(chip).onSelected!(true);
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      final r = tester.getRect(chip);
      expect(r.left, greaterThanOrEqualTo(0), reason: '$label cut on the left');
      expect(r.right, lessThanOrEqualTo(360), reason: '$label cut on right');
      expect(r.height, greaterThanOrEqualTo(44));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('opening on the chef scrolls its chip into view', (tester) async {
    await _pump(tester, HouseholdSection.recipes);
    final l = tester.element(find.byType(HouseholdScreen)).l10n;
    final r = tester.getRect(
      find.widgetWithText(ChoiceChip, l.householdRecipes),
    );
    expect(r.left, greaterThanOrEqualTo(0));
    expect(r.right, lessThanOrEqualTo(360));
    expect(tester.takeException(), isNull);
  });
}
