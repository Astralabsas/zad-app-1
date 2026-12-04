// Walks the app's screens on a real Android emulator (test/support/screen_tour.dart),
// after the customer journeys (test/support/journeys.dart).
// Runs only in .github/workflows/emulator-visual-check.yml (cloud); never
// build or run an emulator in the codespace. No server.
//
// Pictures are taken by the host, not the app: each «ZADSHOT|name» line asks
// .github/scripts/visual_check.sh for an `adb screencap`, so what was already
// photographed survives an emulator that dies half way.

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/app/wiring/zad_wiring.dart';

import '../test/support/journeys.dart';
import '../test/support/screen_tour.dart';
import '../test/support/shell_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final harness = ShellHarness();

  setUpAll(() async {
    // Unit tests get this from test/flutter_test_config.dart; this runs apart.
    wireZad();
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
    await harness.open();
  });

  Future<void> shot(String name) async {
    debugPrintSynchronously('ZADSHOT|$name');
    // The host needs the frame to stay while it captures.
    await Future<void>.delayed(const Duration(milliseconds: 2500));
  }

  // First: a few minutes at most, so a tour that runs long or an emulator
  // that dies late cannot cost them.
  defineJourneys(harness, (_) => shot);

  testWidgets('every screen, photographed', (tester) async {
    final tour = ScreenTour(tester, harness, shot);
    await tour.run();
    debugPrintSynchronously('ZADVISITED|${tour.visited.join(',')}');
    for (final finding in tour.findings) {
      debugPrintSynchronously('ZADFINDING|$finding');
    }
    expect(tour.findings, isEmpty, reason: tour.findings.join('\n'));
  }, timeout: const Timeout(Duration(minutes: 25)));
}
