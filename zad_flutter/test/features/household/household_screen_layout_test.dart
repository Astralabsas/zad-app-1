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
import 'package:zad/features/home/presentation/sections_grid.dart';
import 'package:zad/features/household/presentation/household_screen.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/navigation/destinations.dart';
import 'package:zad/shared/navigation/zad_slots.dart';
import 'package:zad/shared/worlds/application/world_views.dart';

import '../../support/fonts.dart';
import '../../support/quiet_household.dart';

// The «الأجهزة» chip reads who holds the phone (child, kids mode).
class _Kids extends KidsModeController {
  @override
  KidsModeState build() => (manual: false, pinUnlocked: false);
}

const ZadHouseView _view = ZadHouseView(
  lowStock: ViewNumber(value: 11, source: 'zad_inventory'),
  expiring7d: ViewNumber(value: 3, source: 'zad_inventory'),
  nextAppointment: ViewNextAppointment(title: 'دكتور الأسنان', startsAt: null),
);

Future<void> _pump(
  WidgetTester tester,
  HouseholdSection section, {
  Size size = const Size(360, 640),
  bool embedded = true,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  const body = SizedBox.expand(key: Key('section-body'));
  ZadSlots.pantryView = ({shortagesFirst = false}) => body;
  ZadSlots.shoppingListView = () => body;
  ZadSlots.pharmacyView = () => body;
  ZadSlots.recipesView = () =>
      const SizedBox.expand(key: Key('chef-page-body'));
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ...quietOrbOverrides,
        houseViewProvider.overrideWith((ref) async => _view),
        pantryControllerProvider.overrideWith(QuietPantry.new),
        familyControllerProvider.overrideWith(QuietFamily.new),
        kidsModeProvider.overrideWith(_Kids.new),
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
        home: HouseholdScreen(initialSection: section, embedded: embedded),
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

  testWidgets('opened on the last chip, the way back is still on screen', (
    tester,
  ) async {
    await _pump(
      tester,
      HouseholdSection.pharmacy,
      size: const Size(320, 640),
      embedded: false,
    );
    final back = tester.getRect(find.byIcon(Icons.arrow_back_ios_new_rounded));
    expect(back.left, greaterThanOrEqualTo(0));
    expect(back.right, lessThanOrEqualTo(320));
  });

  test('the pantry draws no sister strip: the rail has all its room', () {
    // Pantry's sisters are its room. A new one needs a chip here, or the
    // strip back (pantry_view.dart).
    expect(
      <String>[
        for (final s in zadSections)
          if (s.group == ZadSectionGroup.kitchen) s.id,
      ],
      <String>['inventory', 'chef'],
    );
  });

  testWidgets('every chip can be fully on screen and the chef is there', (
    tester,
  ) async {
    await _pump(tester, HouseholdSection.pantry);
    final l = tester.element(find.byType(HouseholdScreen)).l10n;
    final labels = <(Type, String)>[
      (ChoiceChip, l.worldLabelInv),
      (ChoiceChip, l.worldLabelShop),
      (ChoiceChip, l.worldLabelPh),
      (ActionChip, l.worldLabelChef),
    ];
    for (final (type, label) in labels) {
      final chip = find.ancestor(
        of: find.text(label),
        matching: find.byType(type),
      );
      expect(chip, findsOneWidget, reason: '$label is in the row');
      // Bring it in the way a thumb would: a sideways drag on the row.
      await tester.ensureVisible(chip);
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      final r = tester.getRect(chip);
      expect(r.left, greaterThanOrEqualTo(0), reason: '$label cut on the left');
      // A hair over: where a scroll stops is not a round number.
      expect(r.right, lessThan(360.01), reason: '$label cut on right');
      expect(r.height, greaterThanOrEqualTo(44));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('the chef chip is on screen at 360x800 without a scroll', (
    tester,
  ) async {
    await _pump(tester, HouseholdSection.pantry, size: const Size(360, 800));
    final l = tester.element(find.byType(HouseholdScreen)).l10n;
    final chef = find.ancestor(
      of: find.text(l.worldLabelChef),
      matching: find.byType(ActionChip),
    );
    expect(chef, findsOneWidget);
    // No ensureVisible and no drag: it must already sit inside the screen.
    final r = tester.getRect(chef);
    expect(r.left, greaterThanOrEqualTo(0), reason: 'chef cut on the left');
    expect(r.right, lessThanOrEqualTo(360), reason: 'chef cut on the right');
    expect(r.top, greaterThanOrEqualTo(0));
    expect(r.bottom, lessThanOrEqualTo(800));
    // Right after the pantry chip, before shopping: the row's tree order.
    final order = tester
        .widgetList<Widget>(
          find.byWidgetPredicate((w) => w is ChoiceChip || w is ActionChip),
        )
        .map((w) {
          final label = w is ChoiceChip ? w.label : (w as ActionChip).label;
          return (label as Text).data;
        })
        .toList();
    expect(order.take(3).toList(), <String?>[
      l.worldLabelInv,
      l.worldLabelChef,
      l.worldLabelShop,
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('selecting a section scrolls its chip into view', (tester) async {
    await _pump(tester, HouseholdSection.pantry);
    final l = tester.element(find.byType(HouseholdScreen)).l10n;
    final chip = find.widgetWithText(ChoiceChip, l.worldLabelPh);
    tester.widget<ChoiceChip>(chip).onSelected!(true);
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final r = tester.getRect(chip);
    expect(r.left, greaterThanOrEqualTo(0));
    expect(r.right, lessThanOrEqualTo(360));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the chef opens as a page of its own with a way back', (
    tester,
  ) async {
    await _pump(tester, HouseholdSection.pantry);
    final l = tester.element(find.byType(HouseholdScreen)).l10n;
    final chip = find.ancestor(
      of: find.text(l.worldLabelChef),
      matching: find.byType(ActionChip),
    );
    await tester.ensureVisible(chip);
    await tester.pump(const Duration(milliseconds: 400));
    tester.widget<ActionChip>(chip).onPressed!();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('chef-page-body')), findsOneWidget);
    expect(
      find.byType(HouseholdScreen, skipOffstage: false),
      findsOneWidget,
      reason: 'still below',
    );
    Navigator.of(tester.element(find.byKey(const Key('chef-page-body')))).pop();
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.byKey(const Key('chef-page-body')), findsNothing);
  });
}
