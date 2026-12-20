// The shell's header already stands clear of the status bar. A tab's own
// SafeArea added it again: an empty band over فلوسي's and بيتي's tabs
// (emulator, 2026-12-03).

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/app/shell/zad_bottom_nav_bar.dart';
import 'package:zad/app/shell/zad_chrome.dart';
import 'package:zad/app/zad_shell.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/features/budget/presentation/money_page.dart';
import 'package:zad/features/household/presentation/household_screen.dart';

import '../support/shell_harness.dart';

void main() {
  final harness = ShellHarness();

  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
  });
  setUp(harness.open);

  testWidgets('no second status-bar gap under the header', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('zad/app'),
      (_) async => true,
    );
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(393, 851)
      ..padding = const FakeViewPadding(top: 53)
      ..viewPadding = const FakeViewPadding(top: 53);
    addTearDown(tester.view.reset);
    final container = harness.container('user-1');
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: ZadTheme.light(),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: ZadShell(),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    ZadBottomNavBar bar() =>
        tester.widget<ZadBottomNavBar>(find.byType(ZadBottomNavBar));

    for (final (tab, first) in <(ZadNavDestination, Finder)>[
      (
        ZadNavDestination.money,
        find.descendant(
          of: find.byType(MoneyPage),
          matching: find.text('الفلوس'),
        ),
      ),
      (
        ZadNavDestination.inventory,
        find.descendant(
          of: find.byType(HouseholdScreen),
          matching: find.text('البيت'),
        ),
      ),
    ]) {
      bar().onNavigate(tab);
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
      final header = tester.getRect(find.byType(ZadTopHeader));
      final top = tester.getRect(first.first).top;
      expect(top - header.bottom, inInclusiveRange(0, 24), reason: tab.name);
    }

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });
}
