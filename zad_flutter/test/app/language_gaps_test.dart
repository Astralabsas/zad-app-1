// The whole screen tour in English and Turkish: no Arabic text is drawn.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;

import '../support/fonts.dart';
import '../support/screen_tour.dart';
import '../support/shell_harness.dart';

const String _only = String.fromEnvironment('ZAD_TOUR_LANG');

void main() {
  final harness = ShellHarness();

  setUpAll(() async {
    tz_data.initializeTimeZones();
    for (final l in <String>['ar', 'en', 'tr']) {
      await initializeDateFormatting(l);
    }
    await loadZadFonts();
    await harness.open(currency: 'EGP');
  });

  for (final language in <String>['en', 'tr']) {
    testWidgets(
      'no Arabic is left in $language',
      (tester) async {
        tester.view
          ..physicalSize = const Size(1080, 2340)
          ..devicePixelRatio = 2.75
          ..padding = const FakeViewPadding(top: 136, bottom: 132)
          ..viewPadding = const FakeViewPadding(top: 136, bottom: 132);
        addTearDown(tester.view.reset);
        final tour = ScreenTour(
          tester,
          harness,
          (_) async {},
          locale: Locale(language),
        );
        await tour.run();
        for (final f in tour.findings) {
          debugPrint('ZADFINDING|$language|$f');
        }
        debugPrint('ZADVISITED|$language|${tour.visited.length}');
        expect(
          tour.arabicLeft,
          isEmpty,
          reason: <String>[
            for (final e in tour.arabicLeft.entries)
              'ZADARABIC|${e.value}|${e.key.replaceAll('\n', ' ')}',
          ].join('\n'),
        );
      },
      skip: _only.isNotEmpty && _only != language,
      timeout: const Timeout(Duration(minutes: 8)),
    );
  }
}
