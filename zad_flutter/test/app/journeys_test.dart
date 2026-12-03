// The customer journeys (test/support/journeys.dart) at the emulator's size
// (pixel_5). The same ones run on the cloud emulator, with pictures.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;

import '../support/fonts.dart';
import '../support/journeys.dart';
import '../support/shell_harness.dart';

void main() {
  final harness = ShellHarness();

  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
    await loadZadFonts();
  });

  defineJourneys(
    harness,
    (_) => (name) async {},
    prepare: (tester) {
      tester.view
        ..physicalSize = const Size(1080, 2340)
        ..devicePixelRatio = 2.75
        ..padding = const FakeViewPadding(top: 136, bottom: 132)
        ..viewPadding = const FakeViewPadding(top: 136, bottom: 132);
      addTearDown(tester.view.reset);
    },
  );
}
