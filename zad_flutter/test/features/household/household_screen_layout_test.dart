// «البيت»: a plain title, ONE row to choose التسوق / المخزن / الدوا / الأجهزة,
// the chosen section under it and one «المزيد» list at its end. Held to a
// 360x640 phone at text scale 1.3, light and dark.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/household/presentation/household_screen.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/navigation/destinations.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/navigation/zad_slots.dart';
import 'package:zad/shared/worlds/world_scaffold.dart';
import 'package:zad/shared/worlds/zad_world.dart';

import '../../support/fonts.dart';
import '../../support/quiet_household.dart';

class _Kids extends KidsModeController {
  new({required this.manual});

  final bool manual;

  @override
  KidsModeState build() => (manual: manual, pinUnlocked: false);
}

/// A section as the real ones are: a world page that scrolls, so the plain
/// scope can put its footer at the end.
Widget _section(String id) => ZadWorldScaffold(
  key: Key(id),
  world: ZadWorld.inv,
  title: 'TITLE-$id',
  stateLine: 'state-$id',
  stage: const SizedBox(height: 120),
  slivers: const <Widget>[],
);

Future<void> _pump(
  WidgetTester tester,
  HouseholdSection section, {
  Size size = const Size(360, 640),
  bool kids = false,
  bool dark = false,
  bool embedded = true,
}) async {
  ZadColors.isDark = dark;
  addTearDown(() => ZadColors.isDark = false);
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  ZadSlots.pantryView = ({shortagesFirst = false}) => _section('pantry');
  ZadSlots.shoppingListView = () => _section('shopping');
  ZadSlots.pharmacyView = () => _section('pharmacy');
  ZadSlots.smartHomeView = () => _section('devices');
  ZadSlots.recipesView = () =>
      const SizedBox.expand(key: Key('chef-page-body'));
  ZadScreens.worldScreen = (w) => switch (w) {
    ZadWorld.chef => showChefPage,
    _ => (c) async {},
  };
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ...quietOrbOverrides,
        pantryControllerProvider.overrideWith(QuietPantry.new),
        familyControllerProvider.overrideWith(QuietFamily.new),
        kidsModeProvider.overrideWith(() => _Kids(manual: kids)),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: dark ? ZadTheme.dark() : ZadTheme.light(),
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

Finder _seg(String label) => find.descendant(
  of: find.byKey(const ValueKey<String>('house-sections')),
  matching: find.text(label),
);

void main() {
  setUpAll(loadZadFonts);

  testWidgets('a plain title, one row of four, and the section under it', (
    tester,
  ) async {
    await _pump(tester, HouseholdSection.pantry);
    expect(find.text('البيت'), findsOneWidget);
    expect(find.byType(SegmentedButton<HouseholdSection>), findsOneWidget);
    for (final label in <String>['التسوق', 'المخزن', 'الدوا', 'الأجهزة']) {
      expect(_seg(label), findsOneWidget, reason: label);
    }
    // No chips, no strip, no scene title of the section.
    expect(find.byType(ChoiceChip), findsNothing);
    expect(find.byType(ActionChip), findsNothing);
    expect(find.text('TITLE-pantry'), findsNothing);
    final body = tester.getRect(find.byKey(const Key('pantry')));
    expect(body.top, lessThanOrEqualTo(640 * 0.3));
    expect(body.height, greaterThanOrEqualTo(640 * 0.6));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the row switches the section, in the order of the design', (
    tester,
  ) async {
    await _pump(tester, HouseholdSection.pantry);
    final xs = <double>[
      for (final l in <String>['التسوق', 'المخزن', 'الدوا', 'الأجهزة'])
        tester.getCenter(_seg(l)).dx,
    ];
    // Right to left: the first is the rightmost.
    expect(xs, orderedEquals(<double>[...xs]..sort((a, b) => b.compareTo(a))));
    await tester.tap(_seg('الدوا'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('pharmacy')), findsOneWidget);
    expect(
      find.byKey(const Key('pantry'), skipOffstage: false),
      findsOneWidget,
    );
    await tester.tap(_seg('التسوق'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('shopping')), findsOneWidget);
  });

  testWidgets('devices are not offered to a child or in kids mode', (
    tester,
  ) async {
    await _pump(tester, HouseholdSection.pantry, kids: true);
    expect(_seg('الأجهزة'), findsNothing);
    expect(_seg('التسوق'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('every segment is 44dp and inside a 360dp screen', (
    tester,
  ) async {
    await _pump(tester, HouseholdSection.pantry);
    for (final l in <String>['التسوق', 'المخزن', 'الدوا', 'الأجهزة']) {
      final r = tester.getRect(
        find.ancestor(of: _seg(l), matching: find.byType(TextButton)),
      );
      expect(r.left, greaterThanOrEqualTo(0), reason: l);
      expect(r.right, lessThanOrEqualTo(360), reason: l);
      expect(r.height, greaterThanOrEqualTo(44), reason: l);
    }
  });

  testWidgets('«المزيد» ends the section and holds what the chips held', (
    tester,
  ) async {
    await _pump(tester, HouseholdSection.pantry);
    final more = find.byKey(const ValueKey<String>('more-list'));
    await tester.scrollUntilVisible(more, 200);
    final l = tester.element(find.byType(HouseholdScreen)).l10n;
    for (final w in <ZadWorld>[
      ZadWorld.chef,
      ZadWorld.prices,
      ZadWorld.family,
    ]) {
      expect(
        find.descendant(of: more, matching: find.text(w.label(l))),
        findsOneWidget,
        reason: w.name,
      );
    }
    // The three sections are the row, not lines of the list.
    expect(
      find.descendant(of: more, matching: find.text(ZadWorld.shop.label(l))),
      findsNothing,
    );
  });

  testWidgets('the chef opens as a page of its own with a way back', (
    tester,
  ) async {
    await _pump(tester, HouseholdSection.pantry);
    final l = tester.element(find.byType(HouseholdScreen)).l10n;
    final more = find.byKey(const ValueKey<String>('more-list'));
    await tester.scrollUntilVisible(more, 200);
    final row = find.descendant(
      of: more,
      matching: find.text(l.worldLabelChef),
    );
    await tester.ensureVisible(row);
    await tester.pump();
    await tester.tap(row);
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

  testWidgets('pushed, it has a back arrow; a section can be the first', (
    tester,
  ) async {
    await _pump(
      tester,
      HouseholdSection.shopping,
      embedded: false,
      size: const Size(360, 800),
    );
    expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsOneWidget);
    expect(find.byKey(const Key('shopping')), findsOneWidget);
    expect(find.byKey(const Key('pantry'), skipOffstage: false), findsNothing);
  });

  testWidgets('no overflow at 360x640 and 1.3x text, light and dark', (
    tester,
  ) async {
    for (final dark in <bool>[false, true]) {
      for (final s in HouseholdSection.values) {
        if (s == HouseholdSection.recipes) continue;
        await _pump(tester, s, dark: dark);
        expect(tester.takeException(), isNull, reason: '$s dark=$dark');
        await tester.pumpWidget(const SizedBox());
      }
    }
  });
}
