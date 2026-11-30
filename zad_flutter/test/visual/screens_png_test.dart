// Renders the screens the owner reviews by eye to PNG files, with no emulator:
// the real widgets, the real Cairo/Inter fonts, a 360x800 phone at 3x.
// Run by .github/workflows/screens-png.yml with --update-goldens, which writes
// the PNGs to test/visual/out/. Never compared against anything — this is a
// camera, not a gate (it is skipped by a plain `flutter test`).
@Tags(['screens-png'])
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/app/shell/zad_bottom_nav_bar.dart';
import 'package:zad/app/zad_shell.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/features/onboarding/presentation/intro_screen.dart';

import '../support/fonts.dart';
import '../support/shell_harness.dart';

void main() {
  final harness = ShellHarness();

  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
    await harness.open();
  });

  Widget app(ProviderContainer container, Widget home) =>
      UncontrolledProviderScope(
        container: container,
        child: RepaintBoundary(
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ZadTheme.light(),
            locale: const Locale('ar'),
            home: Directionality(textDirection: TextDirection.rtl, child: home),
          ),
        ),
      );

  testWidgets('welcome, الرئيسية، فلوسي، بيتي، عيلتي', (tester) async {
    await loadZadFonts();
    // The chat card's recorder and Home's exit prompt have no plugin here.
    for (final channel in const ['com.llfbandit.record/messages', 'zad/app']) {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        MethodChannel(channel),
        (_) async => null,
      );
    }
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);

    final container = harness.container('user-1');
    addTearDown(container.dispose);

    Future<void> shot(String name) async {
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
      tester.takeException(); // offline: a screen that wanted the server says so
      await expectLater(
        find.byType(RepaintBoundary).first,
        matchesGoldenFile('out/$name.png'),
      );
    }

    await tester.pumpWidget(app(container, const IntroScreen()));
    await shot('00_welcome');
    for (var page = 1; page <= 3; page++) {
      final next = find.byType(FilledButton);
      if (next.evaluate().isEmpty) break;
      await tester.tap(next.first, warnIfMissed: false);
      await shot('0${page}_welcome_page_$page');
    }

    await tester.pumpWidget(app(container, const ZadShell()));
    await shot('10_home');

    ZadBottomNavBar bar() =>
        tester.widget<ZadBottomNavBar>(find.byType(ZadBottomNavBar));
    var n = 11;
    for (final (tab, name) in <(ZadNavDestination, String)>[
      (ZadNavDestination.money, 'money'),
      (ZadNavDestination.inventory, 'inventory'),
      (ZadNavDestination.family, 'family'),
    ]) {
      bar().onNavigate(tab);
      await shot('${n++}_$name');
    }

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
