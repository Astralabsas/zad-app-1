import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/features/home/presentation/house_scene.dart';
import 'package:zad/features/home/presentation/interactive_house_map.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/inventory/domain/inventory_item.dart';
import 'package:zad/shared/inventory/domain/shortage.dart';
import 'package:zad/shared/navigation/shell_navigation.dart';
import 'package:zad/shared/navigation/zad_screens.dart';

import '../../support/fonts.dart';
import '../../support/quiet_household.dart';
import '../../support/shell_harness.dart';

void main() {
  final harness = ShellHarness();
  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
    await loadZadFonts();
  });
  setUp(harness.open);

  Future<ProviderContainer> pump(
    WidgetTester tester, {
    double width = 412,
    bool reducedMotion = false,
    VoidCallback? onAsk,
    PantryView? pantry,
    TextDirection direction = TextDirection.rtl,
  }) async {
    final container = harness.container(
      'user-1',
      household: pantry == null
          ? null
          : <Override>[
              pantryControllerProvider.overrideWith(() => QuietPantry(pantry)),
              ...quietHouseholdOverrides.skip(1),
            ],
    );
    addTearDown(container.dispose);
    await tester.binding.setSurfaceSize(Size(width, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: ZadTheme.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(1.3),
              disableAnimations: reducedMotion,
            ),
            child: child!,
          ),
          home: Directionality(
            textDirection: direction,
            child: Scaffold(
              body: SingleChildScrollView(
                child: InteractiveHouseMap(onAsk: onAsk, showBudget: false),
              ),
            ),
          ),
        ),
      ),
    );
    // Zado breathes forever: never pumpAndSettle.
    await tester.pump(const Duration(milliseconds: 200));
    return container;
  }

  Finder room(String id) => find.byKey(ValueKey<String>('house-room-$id'));

  for (final width in <double>[320, 412]) {
    testWidgets('every room opens its place at ${width.toInt()} wide', (
      tester,
    ) async {
      final opened = <String>[];
      ZadScreens.showTasbihaScreen = (_) async => opened.add('tasbiha');
      ZadScreens.showMaintenanceScreen = (_) async => opened.add('maint');
      ZadScreens.showHouseholdSection = (_, s) async => opened.add(s.name);
      var asked = 0;
      final container = await pump(tester, width: width, onAsk: () => asked++);

      Future<void> tap(String id) async {
        await tester.tap(room(id));
        for (var i = 0; i < 12; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      for (final id in <String>[
        'office',
        'salon',
        'health',
        'kitchen',
        'shopping',
        'garage',
        'garden',
        'attic',
      ]) {
        final size = tester.getSize(room(id));
        expect(size.shortestSide, greaterThanOrEqualTo(48), reason: id);
        final shell = container.read(shellNavigationProvider.notifier)..shown();
        await tap(id);
        if (id == 'office') {
          expect(container.read(shellNavigationProvider), ShellTab.money);
        }
        if (id == 'salon') {
          expect(container.read(shellNavigationProvider), ShellTab.family);
        }
        shell.shown();
      }
      expect(opened, <String>[
        'pharmacy',
        'pantry',
        'shopping',
        'maint',
        'tasbiha',
        'devices',
      ]);

      await tester.tap(find.byKey(const ValueKey<String>('house-ask')));
      expect(asked, 1);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('each room says its name and status', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, width: 320);
    final house = tester.widget<HouseScene>(find.byType(HouseScene));
    for (final r in house.rooms.where((r) => r.id != 'attic')) {
      expect(r.status, isNotEmpty, reason: r.id);
      expect(
        find.descendant(of: room(r.id), matching: find.text(r.status)),
        findsOneWidget,
        reason: r.id,
      );
      expect(
        find.bySemanticsLabel('${r.name}, ${r.status}'),
        findsOneWidget,
        reason: r.id,
      );
    }
    semantics.dispose();
  });

  testWidgets('with animations off a room opens at once', (tester) async {
    var opened = 0;
    ZadScreens.showMaintenanceScreen = (_) async => opened++;
    await pump(tester, reducedMotion: true);
    await tester.tap(room('garage'));
    expect(opened, 1);
  });

  testWidgets('with animations on it zooms first, then opens', (tester) async {
    var opened = 0;
    ZadScreens.showMaintenanceScreen = (_) async => opened++;
    await pump(tester);
    await tester.tap(room('garage'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(opened, 0);
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(opened, 1);
  });

  const rice = InventoryItem(id: '1', userId: 'u', itemName: 'رز', quantity: 0);
  const short = PantryView(
    items: <InventoryItem>[rice],
    shortages: <Shortage>[
      Shortage(item: rice, reason: ShortageReason.outOfStock),
    ],
  );
  Finder ask() => find.byKey(const ValueKey<String>('house-ask'));
  Finder need() => find.byKey(const ValueKey<String>('house-need'));

  for (final direction in TextDirection.values) {
    testWidgets('a need brings Zado to the room (${direction.name})', (
      tester,
    ) async {
      final opened = <String>[];
      ZadScreens.showHouseholdSection = (_, s) async => opened.add(s.name);
      var asked = 0;
      await pump(
        tester,
        width: 320,
        pantry: short,
        direction: direction,
        onAsk: () => asked++,
      );
      final kitchen = tester.getRect(room('kitchen'));
      final zado = tester.getRect(ask());
      expect(kitchen.contains(zado.center), isTrue);
      expect(zado.shortestSide, greaterThanOrEqualTo(48));
      for (final text in tester.widgetList<Text>(
        find.descendant(of: room('kitchen'), matching: find.byType(Text)),
      )) {
        expect(tester.getRect(find.text(text.data!)).overlaps(zado), isFalse);
      }
      expect(tester.getSize(need()).shortestSide, greaterThanOrEqualTo(48));
      expect(
        find.byKey(const ValueKey<String>('house-need-glow')),
        findsOneWidget,
      );
      await tester.tap(ask());
      expect(asked, 1);
      await tester.tap(need());
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(opened, <String>['pantry']);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('with no need Zado waits by the garden and asks', (tester) async {
    var asked = 0;
    await pump(tester, onAsk: () => asked++);
    expect(need(), findsNothing);
    expect(
      tester.getTopLeft(ask()).dy,
      greaterThan(tester.getBottomLeft(room('kitchen')).dy),
    );
    await tester.tap(find.byKey(const ValueKey<String>('house-ask-bubble')));
    expect(asked, 1);
  });

  testWidgets('with animations off Zado is placed at once', (tester) async {
    Widget house(String? doses) => MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: ProviderScope(
          overrides: quietHouseholdOverrides,
          child: Scaffold(
            body: HouseScene(
              rooms: <HouseRoom>[
                HouseRoom(
                  id: 'health',
                  name: 'h',
                  need: doses,
                  onTap: () => null,
                ),
              ],
              sky: HouseSky.night,
              askLabel: 'ask',
              onAsk: null,
              seated: 4,
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(house(null));
    await tester.pumpWidget(house('dose'));
    await tester.pump();
    expect(
      tester.getRect(room('health')).contains(tester.getCenter(ask())),
      isTrue,
    );
  });

  testWidgets('the fridge holds what the pantry holds', (tester) async {
    Finder fridge(int i) => find.byKey(ValueKey<String>('house-fridge-$i'));
    await pump(tester, pantry: short);
    expect(fridge(0), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await pump(
      tester,
      pantry: PantryView(
        items: <InventoryItem>[
          for (var i = 0; i < 8; i++)
            InventoryItem(id: '$i', userId: 'u', itemName: 'رز', quantity: 1),
        ],
      ),
    );
    expect(fridge(5), findsOneWidget);
    expect(fridge(6), findsNothing);
  });

  test('the sky follows the hour', () {
    expect(HouseSky.at(12), HouseSky.day);
    expect(HouseSky.at(18), HouseSky.sunset);
    expect(HouseSky.at(23), HouseSky.night);
    expect(HouseSky.at(3), HouseSky.night);
  });
}
