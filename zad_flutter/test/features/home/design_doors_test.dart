// The design's rooms on «كل الأقسام» and the home grids: the new doors, and
// the gates they keep.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/core/design/zad_look.dart';
import 'package:zad/core/design/zad_look_setting.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/home/presentation/all_sections_screen.dart';
import 'package:zad/features/home/presentation/sections_grid.dart';
import 'package:zad/features/home/presentation/today_page.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';

import '../../support/fonts.dart';
import '../../support/shell_harness.dart';

void main() {
  final harness = ShellHarness();
  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
    await loadZadFonts();
  });
  setUp(harness.open);

  Future<ZadL10n> pump(
    WidgetTester tester,
    Widget page, {
    List<Override> extra = const <Override>[],
    ZadLook? look,
  }) async {
    final container = harness.container('user-1', extra: extra);
    addTearDown(container.dispose);
    if (look != null) container.read(zadLookProvider.notifier).set(look);
    await tester.binding.setSurfaceSize(const Size(412, 4000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: ZadTheme.light(),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: page),
          ),
        ),
      ),
    );
    // Zado breathes forever: never pumpAndSettle.
    await tester.pump(const Duration(milliseconds: 300));
    return tester.element(find.byWidget(page)).l10n;
  }

  testWidgets('an adult sees every new door', (tester) async {
    final l = await pump(
      tester,
      const AllSectionsScreen(),
      extra: <Override>[privateSpaceAllowedProvider.overrideWithValue(true)],
    );
    for (final name in <String>[
      l.brainCardAnalysisTitle,
      l.familyChatCardTitle,
      l.emergencyCardTitle,
      l.psTitle,
      l.brainCardLogTitle,
      l.brainCardMemoryTitle,
      l.zadLookTitle,
    ]) {
      expect(find.text(name), findsOneWidget, reason: name);
    }
  });

  testWidgets('a child is offered neither the private space nor the house', (
    tester,
  ) async {
    final l = await pump(
      tester,
      const AllSectionsScreen(),
      extra: <Override>[isChildRoleProvider.overrideWithValue(true)],
    );
    expect(find.text(l.psTitle), findsNothing);
    expect(find.text(l.smartHomeChip), findsNothing);
    expect(find.text(l.brainCardMemoryTitle), findsOneWidget);
  });

  for (final (hour, shown) in <(int, bool)>[(9, false), (19, true)]) {
    testWidgets('close the day at $hour UTC is shown: $shown', (tester) async {
      harness.now = DateTime.utc(2026, 9, 20, hour);
      final l = await pump(tester, const AllSectionsScreen());
      expect(find.text(l.homeCloseDay), shown ? findsOneWidget : findsNothing);
    });
  }

  testWidgets('the close-day door opens its sheet, then leaves', (
    tester,
  ) async {
    harness.now = DateTime.utc(2026, 9, 20, 19);
    final l = await pump(tester, const AllSectionsScreen());
    await tester.tap(find.text(l.homeCloseDay));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(BottomSheet), findsOneWidget);
    Navigator.of(tester.element(find.byType(BottomSheet))).pop();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(BottomSheet), findsNothing);
    expect(tester.takeException(), isNull);
  });

  Widget today() => TodayPage(
    greeting: 'hi',
    pose: CompanionState.happy,
    onZadoTap: () {},
    onCamera: () {},
    onRefresh: () async {},
  );

  testWidgets('the living home has one door to every section', (tester) async {
    await pump(tester, today());
    expect(find.byType(SectionsGrid), findsNothing);
    await tester.tap(find.byKey(const ValueKey<String>('today-all-sections')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(AllSectionsScreen), findsOneWidget);
  });

  for (final look in <ZadLook>[ZadLook.calm, ZadLook.luxe]) {
    testWidgets('the ${look.name} home has eight tiles', (tester) async {
      final opened = <String>[];
      ZadScreens.showHouseholdSection = (_, s) async => opened.add(s.name);
      final l = await pump(tester, today(), look: look);
      expect(find.byType(SectionTile), findsNWidgets(8));
      await tester.tap(find.text(l.drawerShopping));
      expect(opened, <String>['shopping']);
    });
  }
}
