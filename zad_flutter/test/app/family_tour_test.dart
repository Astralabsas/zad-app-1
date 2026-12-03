// The family part of the emulator tour (test/support/screen_tour.dart), run
// here at the emulator's size (pixel_5): every tap finds its target and opens
// the page it is named after.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/features/family/presentation/family_chat_screen.dart';
import 'package:zad/features/family/presentation/family_sections.dart';

import '../support/fonts.dart';
import '../support/screen_tour.dart';
import '../support/shell_harness.dart';

void main() {
  final harness = ShellHarness();

  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
    await loadZadFonts();
    await harness.open();
  });

  testWidgets('the family chat and members pages are reached', (tester) async {
    tester.view
      ..physicalSize = const Size(1080, 2340)
      ..devicePixelRatio = 2.75
      ..padding = const FakeViewPadding(top: 136, bottom: 132)
      ..viewPadding = const FakeViewPadding(top: 136, bottom: 132);
    addTearDown(tester.view.reset);

    final opened = <String>{};
    final tour = ScreenTour(tester, harness, (name) async {
      if (name.endsWith('_family_chat') &&
          find.byType(FamilyChatScreen).evaluate().isNotEmpty) {
        opened.add('chat');
      }
      if (name.endsWith('_family_members') &&
          find
              .byWidgetPredicate(
                (w) =>
                    w is FamilySectionScreen &&
                    w.section == FamilySection.members,
              )
              .evaluate()
              .isNotEmpty) {
        opened.add('members');
      }
    });
    await tour.run(familyOnly: true);

    expect(tour.findings.where((f) => f.contains('not on screen')), isEmpty);
    expect(opened, <String>{'chat', 'members'});
  });
}
