// Plan 5.2a: the four-tab layout behind a flag. The map places every world
// once; the bar draws four tabs and the centre button; and the old shell is
// what runs while the flag is off.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/app/shell/four_tab_map.dart';
import 'package:zad/app/shell/four_tab_shell.dart';
import 'package:zad/app/shell/zad_bottom_nav_bar.dart';
import 'package:zad/app/shell/zad_tour.dart';
import 'package:zad/app/zad_shell.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/budget/presentation/finances_screen.dart';
import 'package:zad/features/household/presentation/household_screen.dart';
import 'package:zad/shared/navigation/new_nav.dart';
import 'package:zad/shared/navigation/zad_screens.dart';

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

  testWidgets(
    'account sheet opens worlds and Settings in two taps from avatar',
    (tester) async {
      var settingsOpened = 0;
      final beforeSettings = ZadScreens.showSettingsScreen;
      ZadScreens.showSettingsScreen = (c) async {
        settingsOpened++;
      };
      addTearDown(() => ZadScreens.showSettingsScreen = beforeSettings);

      await tester.pumpWidget(
        _app(
          Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showZadAccountSheet(context),
                child: const Text('avatar'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('avatar'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('account-profile')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('account-prem')),
        findsOneWidget,
      );
      final settingsRow = find.byKey(
        const ValueKey<String>('account-settings'),
      );
      expect(settingsRow, findsOneWidget);

      await tester.tap(settingsRow);
      await tester.pumpAndSettle();
      expect(settingsOpened, 1);
    },
  );

  for (final on in <bool>[false, true]) {
    testWidgets('ZadShell with the flag ${on ? 'on' : 'off'}', (tester) async {
      await harness.open();
      await tester.binding.setSurfaceSize(const Size(412, 915));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('zad/app'),
        (_) async => true,
      );
      final container = harness.container(
        'user-1',
        extra: [newNavEnabledProvider.overrideWith(() => _FixedNav(on: on))],
      );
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
      expect(find.byType(ZadBottomNavBar), on ? findsNothing : findsOneWidget);
      expect(find.byType(ZadFourTabBar), on ? findsOneWidget : findsNothing);
      if (!on) return;
      // Each tab is the place itself, not a list of links to it.
      for (final (tab, screen) in <(String, Type)>[
        ('inventory', HouseholdScreen),
        ('money', FinancesScreen),
      ]) {
        expect(find.byType(screen), findsNothing);
        await tester.tap(find.byKey(ValueKey<String>('tab-$tab')));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byType(screen), findsOneWidget);
      }
      // The guided tour has its stops in this layout too.
      for (final key in <GlobalKey>[
        ZadTourKeys.home,
        ZadTourKeys.family,
        ZadTourKeys.house,
        ZadTourKeys.menu,
        ZadTourKeys.more,
        ZadTourKeys.bell,
      ]) {
        expect(key.currentContext, isNotNull);
      }
      await tester.pump(const Duration(seconds: 5));
    });
  }
}

class _FixedNav extends NewNavController {
  new({required this.on});

  final bool on;

  @override
  bool build() => on;
}
