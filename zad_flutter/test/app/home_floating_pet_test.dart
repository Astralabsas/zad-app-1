// رفيق زاد floats over the bar on Home (F2, owner 2026-12-01), beside the
// Zado of Home's scene.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/app/shell/zad_bottom_nav_bar.dart';
import 'package:zad/app/zad_shell.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/shared/companion/presentation/companion_pet.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';
import 'package:zad/shared/worlds/world_scene.dart' show ScaledScene;

import '../support/shell_harness.dart';

void main() {
  final harness = ShellHarness();

  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
  });
  setUp(harness.open);

  testWidgets(
    'Home has the floating pet and the scene Zado; other tabs no pet',
    (tester) async {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('zad/app'),
        (_) async => true,
      );
      // A phone, so the scene and the pet stand where a customer sees them.
      await tester.binding.setSurfaceSize(const Size(412, 915));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final container = harness.container('user-1');
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: ZadTheme.light(),
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: ZadShell(),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));

      final pet = find.byType(CompanionFloatingPet);
      expect(pet, findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('pet-floating-drag')),
        findsOneWidget,
      );
      // Both (owner, 2026-12-01): the scene's Zado stays, the pet floats.
      final painting = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is ScaledScene,
      );
      final scene = find.descendant(
        of: find
            .ancestor(of: painting.first, matching: find.byType(Stack))
            .first,
        matching: find.byType(CompanionOrb),
      );
      expect(scene, findsOneWidget);
      final own = find.descendant(of: pet, matching: find.byType(CompanionOrb));
      expect(own, findsOneWidget);
      expect(tester.getRect(own).overlaps(tester.getRect(scene)), isFalse);

      tester
          .widget<ZadBottomNavBar>(find.byType(ZadBottomNavBar))
          .onNavigate(ZadNavDestination.money);
      await tester.pump(const Duration(milliseconds: 500));
      expect(pet, findsNothing);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 10));
    },
  );
}
