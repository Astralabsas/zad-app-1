// رفيق زاد has one place on Home, the end of the header's title line (owner,
// 2026-12-03: floating over the page it covered the balance), beside the Zado
// of Home's scene.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/app/shell/zad_bottom_nav_bar.dart';
import 'package:zad/app/shell/zad_chrome.dart';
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
    'Home docks the pet in the header, over nothing; other tabs no pet',
    (tester) async {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('zad/app'),
        (_) async => true,
      );
      // A narrow phone: the title line has the least room there.
      await tester.binding.setSurfaceSize(const Size(360, 780));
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

      final pet = find.byType(CompanionDockedPet);
      expect(pet, findsOneWidget);
      final spot = tester.getRect(
        find.byKey(const ValueKey<String>('pet-docked')),
      );
      final header = tester.getRect(find.byType(ZadTopHeader));
      expect(spot.shortestSide, greaterThanOrEqualTo(48));
      // Wholly inside the header: nothing of the page is under it.
      expect(spot.top, greaterThanOrEqualTo(header.top));
      expect(spot.bottom, lessThanOrEqualTo(header.bottom));
      expect(spot.left, greaterThanOrEqualTo(0));
      expect(spot.right, lessThanOrEqualTo(360));
      expect(
        spot.overlaps(
          tester.getRect(
            find
                .descendant(
                  of: find.byType(ZadTopHeader),
                  matching: find.text('الرئيسية'),
                )
                .last,
          ),
        ),
        isFalse,
      );
      // Both (owner, 2026-12-01): the scene's Zado stays, with the pet.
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
