// A camera for every page: walks the emulator's own tour (test/support/
// screen_tour.dart) on the test host and saves each page as a PNG, so a look at
// the whole app needs no emulator. Skipped by a plain `flutter test`:
//
//   flutter test --no-pub --tags screens-png --run-skipped \
//     --dart-define=RENDERS=<folder> --dart-define=TOUR_LANG=ar \
//     --dart-define=TOUR_SIZE=360x1400 test/visual/tour_png_test.dart
//
// What broke while a page was drawn (an overflow, an exception) is printed as
// «ZADFINDING|language|page: what».
@Tags(['screens-png'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;

import '../support/fonts.dart';
import '../support/icons.dart';
import '../support/screen_tour.dart';
import '../support/shell_harness.dart';

const String _out = String.fromEnvironment('RENDERS');
const String _lang = String.fromEnvironment('TOUR_LANG', defaultValue: 'ar');
const String _size = String.fromEnvironment(
  'TOUR_SIZE',
  defaultValue: '360x800',
);
const String _text = String.fromEnvironment('TOUR_TEXT', defaultValue: '1');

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
  // The mic makes a recorder; there is no plugin on a test host.
  setUp(
    () => TestWidgetsFlutterBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.llfbandit.record/messages'),
          (_) async => null,
        ),
  );

  testWidgets(
    'every page, $_lang, $_size',
    (tester) async {
      final side = _size.split('x').map(double.parse).toList();
      tester.view
        ..devicePixelRatio =
            1
        ..physicalSize = Size(side.first, side.last)
        ..padding = const FakeViewPadding(top: 40, bottom: 24)
        ..viewPadding = const FakeViewPadding(top: 40, bottom: 24);
      tester.platformDispatcher.textScaleFactorTestValue = double.parse(_text);
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      Future<void> save(String name) async {
        // The drawings load off the fake clock.
        for (var i = 0; i < 3; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 60)),
          );
          await tester.pump(const Duration(milliseconds: 100));
        }
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byType(RepaintBoundary).first,
        );
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 1.5);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$_out/$name.png')
            ..createSync(recursive: true)
            ..writeAsBytesSync(png!.buffer.asUint8List());
          image.dispose();
        });
      }

      await loadZadIcons(tester);
      // The test host draws a shadow as a solid outline; here the look counts.
      debugDisableShadows = false;
      addTearDown(() => debugDisableShadows = true);
      final tour = ScreenTour(
        tester,
        harness,
        save,
        // ignore: avoid_redundant_argument_values, only the default run is Arabic
        locale: const Locale(_lang),
      );
      await tour.run();
      debugDisableShadows = true;
      for (final f in tour.findings) {
        debugPrint('ZADFINDING|$_lang|$f');
      }
      for (final e in tour.arabicLeft.entries) {
        debugPrint(
          'ZADARABIC|$_lang|${e.value}|${e.key.replaceAll('\n', ' ')}',
        );
      }
      debugPrint('ZADVISITED|$_lang|${tour.visited.length}');
    },
    skip: _out.isEmpty,
    timeout: const Timeout(Duration(minutes: 12)),
  );
}
