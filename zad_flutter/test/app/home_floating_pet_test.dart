// رفيق زاد floats over the bar on every screen (owner, 2026-12-04), and steps
// out where it would stand on something.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/app/shell/four_tab_map.dart';
import 'package:zad/app/shell/four_tab_shell.dart';
import 'package:zad/app/shell/zad_pet_dock.dart';
import 'package:zad/app/zad_shell.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/shared/companion/application/pet_stage_provider.dart';
import 'package:zad/shared/companion/presentation/companion_pet.dart';
import 'package:zad/shared/companion/presentation/pet_stage.dart';

import '../support/shell_harness.dart';

void main() {
  final harness = ShellHarness();
  const spot = ValueKey<String>('pet-floating-drag');
  const phone = Size(360, 780);

  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
  });
  setUp(harness.open);

  Future<(ProviderContainer, GlobalKey<NavigatorState>)> open(
    WidgetTester tester,
  ) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('zad/app'),
      (_) async => true,
    );
    await tester.binding.setSurfaceSize(phone);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = harness.container('user-1');
    addTearDown(container.dispose);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: ZadTheme.light(),
          navigatorKey: navigator,
          navigatorObservers: <NavigatorObserver>[
            container.read(petStageProvider).observer,
          ],
          builder: (_, child) => Directionality(
            textDirection: TextDirection.rtl,
            child: ZadPetDock(navigatorKey: navigator, child: child!),
          ),
          home: const ZadShell(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    return (container, navigator);
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  }

  testWidgets('one pet over the bar on every tab and on a pushed page', (
    tester,
  ) async {
    final (_, navigator) = await open(tester);
    expect(find.byType(CompanionFloatingPet), findsOneWidget);
    final bar = tester.getRect(find.byType(ZadFourTabBar));
    final rect = tester.getRect(find.byKey(spot));
    expect(rect.shortestSide, greaterThanOrEqualTo(48));
    // Beside the pill, level with it; under the header and its add buttons.
    final pill = tester.getRect(
      find.byKey(const ValueKey<String>('four-tab-pill')),
    );
    expect(rect.overlaps(pill), isFalse);
    expect(rect.bottom, lessThanOrEqualTo(bar.bottom));
    expect(rect.top, greaterThanOrEqualTo(ZadPetDock.headerClear));

    for (final tab in <ZadNavDestination>[
      ZadNavDestination.money,
      ZadNavDestination.inventory,
      ZadNavDestination.family,
    ]) {
      tester.widget<ZadFourTabBar>(find.byType(ZadFourTabBar)).onNavigate(tab);
      await settle(tester);
      expect(find.byKey(spot).hitTestable(), findsOneWidget, reason: '$tab');
    }

    // Off the bar a resting pet is not drawn: a page's buttons are there.
    navigator.currentState!.push<void>(
      MaterialPageRoute<void>(builder: (_) => const Scaffold()),
    );
    await settle(tester);
    expect(find.byKey(spot).hitTestable(), findsNothing);
    navigator.currentState!.pop();
    await settle(tester);

    // One the customer moved stays with them on a pushed page.
    await tester.drag(find.byKey(spot), const Offset(0, -300));
    await settle(tester);
    navigator.currentState!.push<void>(
      MaterialPageRoute<void>(builder: (_) => const Scaffold()),
    );
    await settle(tester);
    expect(find.byKey(spot).hitTestable(), findsOneWidget);
    await leave(tester);
  });

  testWidgets('dragged across, it parks on the other side', (tester) async {
    await open(tester);
    final before = tester.getRect(find.byKey(spot));
    await tester.drag(find.byKey(spot), const Offset(220, -200));
    await settle(tester);
    await tester.pump(const Duration(seconds: 6));
    final after = tester.getRect(find.byKey(spot));
    expect(after.center.dy, lessThan(before.center.dy - 150));
    // Tucked at the right edge, partly past it, not left in the middle.
    expect(after.center.dx, greaterThan(phone.width * 0.8));
    await leave(tester);
  });

  testWidgets('a sheet, a full-screen page, a page that declines it and the '
      'drawer each send it away', (tester) async {
    final (container, navigator) = await open(tester);
    final nav = navigator.currentState!;

    Future<void> hidden(Route<void> route) async {
      nav.push<void>(route);
      await settle(tester);
      expect(find.byKey(spot).hitTestable(), findsNothing, reason: '$route');
      nav.pop();
      await settle(tester);
      expect(find.byKey(spot).hitTestable(), findsOneWidget);
    }

    await hidden(
      ModalBottomSheetRoute<void>(
        isScrollControlled: false,
        builder: (_) => const SizedBox(height: 200),
      ),
    );
    await hidden(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => const Scaffold(),
      ),
    );
    await hidden(
      MaterialPageRoute<void>(
        builder: (_) => PetFreePage(
          stage: container.read(petStageProvider),
          child: const Scaffold(),
        ),
      ),
    );

    tester.state<ScaffoldState>(find.byType(Scaffold).first).openDrawer();
    await settle(tester);
    expect(find.byKey(spot).hitTestable(), findsNothing);
    await leave(tester);
  });
}
