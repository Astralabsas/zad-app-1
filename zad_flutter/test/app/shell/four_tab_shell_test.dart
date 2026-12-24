// The shell's one layout: four tabs and زاد in the middle of the bar, each tab
// the place itself; the bar and the header fit a small phone with large text.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/app/shell/four_tab_map.dart';
import 'package:zad/app/shell/four_tab_shell.dart';
import 'package:zad/app/shell/zad_chrome.dart';
import 'package:zad/app/shell/zad_tour.dart';
import 'package:zad/app/zad_shell.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/budget/presentation/finances_screen.dart';
import 'package:zad/features/household/presentation/household_screen.dart';

import '../../support/fonts.dart';
import '../../support/quiet_household.dart';
import '../../support/shell_harness.dart';

Widget _app(Widget child, {Locale locale = const Locale('ar')}) => MaterialApp(
  theme: ZadTheme.light(),
  locale: locale,
  localizationsDelegates: ZadL10n.localizationsDelegates,
  supportedLocales: ZadL10n.supportedLocales,
  home: child,
);

void main() {
  final harness = ShellHarness();

  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
    await loadZadFonts();
  });

  testWidgets('the bar has four tabs and the centre button', (tester) async {
    ZadNavDestination? tapped;
    var chat = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: quietOrbOverrides,
        child: _app(
          Scaffold(
            bottomNavigationBar: ZadFourTabBar(
              current: ZadNavDestination.home,
              onNavigate: (t) => tapped = t,
              onOpenChat: () => chat++,
            ),
          ),
        ),
      ),
    );
    for (final tab in fourTabOrder) {
      expect(find.byKey(ValueKey<String>('tab-${tab.name}')), findsOneWidget);
    }
    for (final label in <String>['النهارده', 'العيلة', 'البيت', 'الفلوس']) {
      expect(find.text(label), findsOneWidget);
    }
    await tester.tap(find.byKey(const ValueKey<String>('four-tab-centre')));
    expect(chat, 1);
    await tester.tap(find.byKey(const ValueKey<String>('tab-money')));
    expect(tapped, ZadNavDestination.money);
  });

  for (final scale in <double>[1, 1.3]) {
    testWidgets('320dp at text scale $scale: the bar and the header fit', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(320, 640)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final fold = ValueNotifier<double>(0);
      addTearDown(fold.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: quietOrbOverrides,
          child: _app(
            Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: Scaffold(
                  body: Align(
                    alignment: Alignment.topCenter,
                    child: ZadSlimHeader(
                      title: 'النهارده',
                      onOpenDrawer: () {},
                      onNotifications: () {},
                      onAvatar: () {},
                      fold: fold,
                      hasUnreadNotifications: true,
                    ),
                  ),
                  bottomNavigationBar: ZadFourTabBar(
                    current: ZadNavDestination.home,
                    onNavigate: (_) {},
                    onOpenChat: () {},
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final menu = tester.getSize(find.byKey(ZadTourKeys.more));
      expect(menu.shortestSide, greaterThanOrEqualTo(44));
      for (final tab in fourTabOrder) {
        final box = tester.getRect(
          find.byKey(ValueKey<String>('tab-${tab.name}')),
        );
        expect(box.shortestSide, greaterThanOrEqualTo(44), reason: tab.name);
        expect(box.left, greaterThanOrEqualTo(0));
        expect(box.right, lessThanOrEqualTo(320));
      }
    });
  }

  testWidgets('each tab is the place itself, and the tour finds its stops', (
    tester,
  ) async {
    await harness.open();
    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('zad/app'),
      (_) async => true,
    );
    final container = harness.container('user-1');
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: _app(const ZadShell()),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    expect(find.byType(ZadFourTabBar), findsOneWidget);
    // The page's buttons stand clear of the bar.
    expect(
      tester.getRect(find.byKey(const ValueKey<String>('page-camera'))).bottom,
      lessThanOrEqualTo(tester.getRect(find.byType(ZadFourTabBar)).top + 0.5),
    );
    for (final (tab, screen) in <(String, Type)>[
      ('inventory', HouseholdScreen),
      ('money', FinancesScreen),
    ]) {
      expect(find.byType(screen), findsNothing);
      await tester.tap(find.byKey(ValueKey<String>('tab-$tab')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(screen), findsOneWidget);
    }
    for (final key in <GlobalKey>[
      ZadTourKeys.home,
      ZadTourKeys.family,
      ZadTourKeys.house,
      ZadTourKeys.menu,
      ZadTourKeys.mic,
      ZadTourKeys.camera,
      ZadTourKeys.more,
      ZadTourKeys.bell,
    ]) {
      expect(key.currentContext, isNotNull);
    }
    await tester.pump(const Duration(seconds: 5));
  });
}
