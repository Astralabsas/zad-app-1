// A camera for the drawn house, like screens_png_test.dart: the Today page at
// 412x900 in each look, day and night. Writes only where the reference folder
// exists, and is skipped by a plain `flutter test`.
@Tags(['screens-png'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/app/shell/four_tab_map.dart';
import 'package:zad/app/shell/four_tab_shell.dart';
import 'package:zad/core/design/zad_look.dart';
import 'package:zad/core/design/zad_look_setting.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/home/presentation/all_sections_screen.dart';
import 'package:zad/features/home/presentation/today_page.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/domain/family_roster.dart';

import '../support/fonts.dart';
import '../support/icons.dart';
import '../support/shell_harness.dart';

const String _out = String.fromEnvironment(
  'RENDERS',
  defaultValue: '/workspaces/ui-ref/renders',
);

final FamilyRoster _roster = FamilyRoster.tryParse(<String, dynamic>{
  'ok': true,
  'members': <Map<String, dynamic>>[
    for (final (i, n) in <String>['كريم', 'عمر', 'نور', 'ليلى'].indexed)
      <String, dynamic>{
        'id': 'm$i',
        'user_id': 'u$i',
        'name': n,
        'is_me': i == 3,
        'kind': i == 1 || i == 2 ? 'child' : 'adult',
        'role': 'admin',
      },
  ],
})!;

void main() {
  final harness = ShellHarness();
  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
    await loadZadFonts();
  });
  setUp(harness.open);
  // The header's mic makes a recorder; there is no plugin on a test host.
  setUp(
    () => TestWidgetsFlutterBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.llfbandit.record/messages'),
          (_) async => null,
        ),
  );

  const shots = <(String, ZadLook, int, Size)>[
    ('living_day', ZadLook.living, 12, Size(412, 900)),
    ('living_sunset', ZadLook.living, 18, Size(412, 900)),
    ('living_night', ZadLook.living, 22, Size(412, 900)),
    ('living_320', ZadLook.living, 12, Size(320, 700)),
    ('calm', ZadLook.calm, 12, Size(412, 900)),
    ('luxe', ZadLook.luxe, 12, Size(412, 900)),
    ('home_living', ZadLook.living, 12, Size(412, 1800)),
    ('home_320', ZadLook.living, 12, Size(320, 1600)),
    ('home_luxe', ZadLook.luxe, 12, Size(412, 1600)),
    ('home_calm', ZadLook.calm, 12, Size(412, 1600)),
    ('all_sections', ZadLook.living, 22, Size(412, 1900)),
  ];
  for (final (name, look, hour, size) in shots) {
    testWidgets(name, (tester) async {
      harness.now = DateTime(2026, 9, 20, hour);
      final container = harness.container(
        'user-1',
        extra: [
          adsAllowedProvider.overrideWithValue(false),
          familyRosterProvider.overrideWith((ref) async => _roster),
          privateSpaceAllowedProvider.overrideWithValue(true),
        ],
      );
      addTearDown(container.dispose);
      container.read(zadLookProvider.notifier).set(look);
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await loadZadIcons(tester);
      // The test host draws a shadow as a solid outline; here the look counts.
      debugDisableShadows = false;
      final shot = GlobalKey();
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: RepaintBoundary(
            key: shot,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: ZadTheme.light(),
              locale: const Locale('ar'),
              localizationsDelegates: ZadL10n.localizationsDelegates,
              supportedLocales: ZadL10n.supportedLocales,
              home: Directionality(
                textDirection: TextDirection.rtl,
                child: Scaffold(
                  // As the shell has it: the bar floats over the page.
                  extendBody: true,
                  bottomNavigationBar: name == 'all_sections'
                      ? null
                      : ZadFourTabBar(
                          current: ZadNavDestination.home,
                          onNavigate: (_) {},
                          onOpenChat: () {},
                        ),
                  body: name == 'all_sections'
                      ? const AllSectionsScreen()
                      : TodayPage(
                          greeting: 'مساء الخير يا سارة',
                          pose: CompanionState.happy,
                          onZadoTap: () {},
                          onCamera: () {},
                          onRefresh: () async {},
                        ),
                ),
              ),
            ),
          ),
        ),
      );
      // The drawings load off the fake clock.
      for (var i = 0; i < 8; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump(const Duration(milliseconds: 150));
      }
      if (Directory(_out).parent.existsSync()) {
        final boundary =
            shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 2);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          File(
              name.contains('home_') || name == 'all_sections'
                  ? '$_out/$name.png'
                  : '$_out/house_$name.png',
            )
            ..createSync(recursive: true)
            ..writeAsBytesSync(png!.buffer.asUint8List());
        });
      }
      debugDisableShadows = true;
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 10));
    });
  }
}
