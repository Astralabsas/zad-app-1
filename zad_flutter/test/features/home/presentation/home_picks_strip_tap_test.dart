// A pick opens its own post or video outside the app.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';
import 'package:zad/features/home/presentation/home_picks_strip.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/modes/application/modes_controller.dart';

import '../../../support/fake_url_launcher.dart';
import '../../../support/fonts.dart';
import '../../../support/quiet_household.dart';
import '../../../support/tap_app.dart';

void main() {
  setUpAll(loadZadFonts);

  testWidgets('each card opens its own link', (tester) async {
    final launcher = fakeUrlLauncher();
    await pumpTapApp(
      tester,
      const Scaffold(body: HomePicksStrip()),
      overrides: [
        isChildRoleProvider.overrideWithValue(false),
        modesControllerProvider.overrideWith(QuietModes.new),
        homePicksProvider.overrideWith(
          (ref) async => const <HomePick>[
            HomePick(
              url: 'https://www.tiktok.com/@a/video/1',
              title: 'وصفة',
              summary: '',
            ),
            HomePick(
              url: 'https://www.instagram.com/p/2',
              title: 'فكرة',
              summary: 'سطر',
            ),
          ],
        ),
      ],
    );
    await tester.tap(find.text('وصفة'));
    await tester.tap(find.text('فكرة'));
    await tester.pump();
    expect(launcher.launched, <(String, PreferredLaunchMode)>[
      (
        'https://www.tiktok.com/@a/video/1',
        PreferredLaunchMode.externalApplication,
      ),
      (
        'https://www.instagram.com/p/2',
        PreferredLaunchMode.externalApplication,
      ),
    ]);
  });
}
