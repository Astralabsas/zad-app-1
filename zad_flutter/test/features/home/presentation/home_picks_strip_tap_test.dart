// A pick opens its own post or video outside the app; a recipe's badge opens
// the kitchen.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';
import 'package:zad/features/home/presentation/home_picks_strip.dart';
import 'package:zad/features/household/presentation/household_screen.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/modes/application/modes_controller.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/navigation/zad_slots.dart';
import 'package:zad/shared/worlds/application/world_views.dart';

import '../../../support/fake_url_launcher.dart';
import '../../../support/fonts.dart';
import '../../../support/quiet_household.dart';
import '../../../support/tap_app.dart';

// The household page asks who holds the phone; the real one reads the store.
class _Kids extends KidsModeController {
  @override
  KidsModeState build() => (manual: false, pinUnlocked: false);
}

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

  testWidgets('a recipe badge opens the kitchen; its card still the video', (
    tester,
  ) async {
    ZadScreens.showHouseholdSection = showHouseholdSection;
    ZadSlots.pantryView = ({shortagesFirst = false}) =>
        const SizedBox.expand(key: Key('pantry-body'));
    final launcher = fakeUrlLauncher();
    const video = 'https://www.youtube.com/watch?v=abc123XYZ';
    await pumpTapApp(
      tester,
      const Scaffold(body: HomePicksStrip()),
      overrides: [
        ...quietHouseholdOverrides,
        isChildRoleProvider.overrideWithValue(false),
        kidsModeProvider.overrideWith(_Kids.new),
        houseViewProvider.overrideWith((ref) async => null),
        homePicksProvider.overrideWith(
          (ref) async => <HomePick>[
            HomePick.fromJson(const <String, Object?>{
              'source_url': video,
              'title': 'كشري',
              'kind': 'recipe',
            })!,
            HomePick.fromJson(const <String, Object?>{
              'source_url': 'https://www.instagram.com/p/2',
              'title': 'عرض',
              'kind': 'offer',
            })!,
          ],
        ),
      ],
    );
    final badge = find.bySemanticsLabel('المطبخ');
    expect(badge, findsOneWidget, reason: 'the recipe only');
    final target = tester.getSize(
      find
          .ancestor(of: find.text('المطبخ'), matching: find.byType(InkWell))
          .first,
    );
    expect(target.width, greaterThanOrEqualTo(44));
    expect(target.height, greaterThanOrEqualTo(44));

    await tester.tap(find.text('كشري'));
    await tester.pump();
    expect(launcher.launched, <(String, PreferredLaunchMode)>[
      (video, PreferredLaunchMode.externalApplication),
    ]);

    launcher.launched.clear();
    await tester.tap(find.text('المطبخ'));
    await tester.pumpAndSettle();
    expect(find.byType(HouseholdScreen), findsOneWidget);
    expect(find.byKey(const Key('pantry-body')), findsOneWidget);
    expect(launcher.launched, isEmpty);
  });
}
