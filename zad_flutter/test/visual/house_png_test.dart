// A camera for the drawn house, like screens_png_test.dart: the Today page at
// 412x900 in each look, day and night. Writes only where the reference folder
// exists, and is skipped by a plain `flutter test`.
@Tags(['screens-png'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/core/design/zad_look.dart';
import 'package:zad/core/design/zad_look_setting.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/features/home/presentation/today_page.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';

import '../support/fonts.dart';
import '../support/shell_harness.dart';

const String _out = '/workspaces/ui-ref/renders';

void main() {
  final harness = ShellHarness();
  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
    await loadZadFonts();
  });
  setUp(harness.open);

  const shots = <(String, ZadLook, int, Size)>[
    ('living_day', ZadLook.living, 12, Size(412, 900)),
    ('living_sunset', ZadLook.living, 18, Size(412, 900)),
    ('living_night', ZadLook.living, 22, Size(412, 900)),
    ('living_320', ZadLook.living, 12, Size(320, 700)),
    ('calm', ZadLook.calm, 12, Size(412, 900)),
    ('luxe', ZadLook.luxe, 12, Size(412, 900)),
  ];
  for (final (name, look, hour, size) in shots) {
    testWidgets(name, (tester) async {
      harness.now = DateTime(2026, 9, 20, hour);
      final container = harness.container('user-1');
      addTearDown(container.dispose);
      container.read(zadLookProvider.notifier).set(look);
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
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
              home: Directionality(
                textDirection: TextDirection.rtl,
                child: Scaffold(
                  body: TodayPage(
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
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
      if (Directory(_out).parent.existsSync()) {
        final boundary =
            shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 2);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$_out/house_$name.png')
            ..createSync(recursive: true)
            ..writeAsBytesSync(png!.buffer.asUint8List());
        });
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 10));
    });
  }
}
