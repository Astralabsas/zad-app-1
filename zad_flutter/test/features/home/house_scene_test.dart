import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/home/application/home_campaign.dart';
import 'package:zad/features/home/presentation/house_scene.dart';
import 'package:zad/features/home/presentation/interactive_house_map.dart';
import 'package:zad/features/home/presentation/today_page.dart';
import 'package:zad/shared/campaigns/domain/campaign.dart';
import 'package:zad/shared/companion/application/pet_care_controller.dart';
import 'package:zad/shared/companion/domain/pet_care.dart';
import 'package:zad/shared/companion/presentation/companion_pet.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/inventory/domain/inventory_item.dart';
import 'package:zad/shared/inventory/domain/shortage.dart';
import 'package:zad/shared/navigation/shell_navigation.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/domain/family_roster.dart';
import 'package:zad/shared/worlds/domain/today_view.dart';

import '../../support/fonts.dart';
import '../../support/quiet_household.dart';
import '../../support/shell_harness.dart';

class _Pet extends PetCareController {
  new(this.care);

  final PetCare? care;

  @override
  PetCare? build() => care;
}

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
    PetCare? pet,
    ActiveCampaign? campaign,
    List<TodayCard> today = const <TodayCard>[],
    Locale locale = const Locale('ar'),
    TextDirection direction = TextDirection.rtl,
  }) async {
    final container = harness.container(
      'user-1',
      extra: <Override>[
        homeCampaignProvider.overrideWithValue(campaign),
        todayViewProvider.overrideWith((ref) async => today),
        // No pet unless a test brings one.
        petCareProvider.overrideWith(() => _Pet(pet)),
        petClockProvider.overrideWithValue(() => harness.now),
      ],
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
          locale: locale,
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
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
                child: Column(
                  children: <Widget>[
                    InteractiveHouseMap(onAsk: onAsk),
                    const HomeNowCard(),
                  ],
                ),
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

  for (final arabic in <bool>[true, false]) {
    testWidgets('an appointment that leads is on the now card (ar: $arabic)', (
      tester,
    ) async {
      var opened = 0;
      ZadScreens.showAppointmentsScreen = (_) async => opened++;
      await pump(
        tester,
        locale: Locale(arabic ? 'ar' : 'en'),
        today: const <TodayCard>[
          TodayCard(kind: 'appointment', why: 'عندك ميعاد خلال ٢٤ ساعة: دكتور'),
        ],
      );
      await tester.pump();
      final card = find.byKey(const ValueKey<String>('home-now'));
      expect(card, findsOneWidget);
      expect(
        find.descendant(of: card, matching: find.textContaining('دكتور')),
        arabic ? findsOneWidget : findsNothing,
      );
      await tester.ensureVisible(card);
      await tester.tap(card);
      expect(opened, 1);
    });
  }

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

  testWidgets('winter reaches the house, and a plain day leaves it', (
    tester,
  ) async {
    HouseScene house() => tester.widget<HouseScene>(find.byType(HouseScene));
    final snow = find.byKey(const ValueKey<String>('world-season-new_year'));
    await pump(tester);
    expect(house().winter, isFalse);
    expect(snow, findsNothing);

    await tester.pumpWidget(const SizedBox());
    await pump(
      tester,
      campaign: ActiveCampaign(
        campaign: Campaign.fromJson(<String, dynamic>{
          'id': 'n',
          'event_key': 'new_year',
          'from_md': '12-28',
          'to_md': '01-05',
          'theme_primary': '#0F3D3E',
          'theme_secondary': '#1E3A8A',
          'badge': '❄️',
          'particles': 'snow',
          'decor': 'pines',
          'banner_title': 'a',
          'banner_body': 'b',
          'cta_text': 'c',
          'cta_prompt': 'p',
          'priority': 1,
        })!,
        start: DateTime.utc(2026, 12, 28),
        end: DateTime.utc(2027, 1, 5),
        intensity: CampaignIntensity.peak,
      ),
    );
    expect(house().winter, isTrue);
    expect(snow, findsOne);
    // The rooms still open under the snow.
    expect(
      find.byKey(const ValueKey<String>('house-room-kitchen')).hitTestable(),
      findsOne,
    );
  });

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
    testWidgets('a need leaves Zado on the path (${direction.name})', (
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
      final zado = tester.getRect(ask());
      expect(zado.shortestSide, greaterThanOrEqualTo(48));
      // Neither a room's tap nor its name is under him, or under the card.
      for (final id in <String>[
        'office',
        'salon',
        'health',
        'kitchen',
        'shopping',
        'garage',
        'garden',
      ]) {
        expect(tester.getRect(room(id)).overlaps(zado), isFalse, reason: id);
      }
      expect(tester.getRect(need()).overlaps(zado), isFalse);
      expect(
        tester.getRect(need()).overlaps(tester.getRect(room('garden'))),
        isFalse,
      );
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
    final bubble = find.byKey(const ValueKey<String>('house-ask-bubble'));
    for (final r in <Finder>[ask(), bubble]) {
      expect(
        tester.getRect(r).overlaps(tester.getRect(room('garden'))),
        isFalse,
      );
    }
    await tester.tap(bubble);
    expect(asked, 1);
  });

  testWidgets('with animations off Zado does not move for a need', (
    tester,
  ) async {
    Widget house(String? doses) => MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: ProviderScope(
          overrides: quietHouseholdOverrides,
          child: Scaffold(
            body: HouseScene(
              rooms: <HouseRoom>[
                HouseRoom(id: 'health', name: 'h', onTap: () => null),
              ],
              call: doses == null
                  ? null
                  : HouseCall(line: doses, room: 'health'),
              sky: HouseSky.night,
              askLabel: 'ask',
              onAsk: null,
              sofa: <RosterMember>[
                for (var i = 0; i < 6; i++)
                  RosterMember(
                    id: '$i',
                    userId: 'u$i',
                    name: 'n',
                    isMe: i == 0,
                    kind: 'adult',
                    role: 'admin',
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(house(null));
    final rest = tester.getRect(ask());
    await tester.pumpWidget(house('dose'));
    await tester.pump();
    expect(tester.getRect(ask()), rest);
    expect(find.byKey(const ValueKey<String>('house-seat-3')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('house-seat-4')), findsNothing);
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
          for (var i = 0; i < 9; i++)
            InventoryItem(id: '$i', userId: 'u', itemName: 'رز', quantity: 1),
        ],
      ),
    );
    expect(fridge(7), findsOneWidget);
    expect(fridge(8), findsNothing);
  });

  testWidgets('the server leads: budget first, though the pantry is short', (
    tester,
  ) async {
    await pump(
      tester,
      pantry: short,
      today: const <TodayCard>[
        TodayCard(kind: 'affiliate', why: 'اعلان'),
        TodayCard(kind: 'budget', why: 'الميزانية قربت تخلص'),
        TodayCard(kind: 'shortage', why: 'الرز خلص'),
      ],
    );
    await tester.pump(const Duration(seconds: 1));
    expect(
      tester.widget<HouseScene>(find.byType(HouseScene)).call?.room,
      'office',
    );
    expect(find.text('الميزانية قربت تخلص'), findsOneWidget);
    // «دلوقتي» does not put the shopping list above what the server chose.
    expect(find.byKey(const ValueKey<String>('home-now')), findsNothing);
    await tester.tap(need());
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(
      ProviderScope.containerOf(tester.element(find.byType(HouseScene)))
          .read(shellNavigationProvider),
      ShellTab.money,
    );
  });

  testWidgets('an appointment has no room: the bubble opens its screen', (
    tester,
  ) async {
    var opened = 0;
    ZadScreens.showAppointmentsScreen = (_) async => opened++;
    await pump(
      tester,
      locale: const Locale('en'),
      today: const <TodayCard>[
        TodayCard(kind: 'appointment', why: 'ميعاد بكرة'),
      ],
    );
    // `why` is Arabic only: another language gets the app's own words.
    expect(find.text('ميعاد بكرة'), findsNothing);
    await tester.tap(need());
    expect(opened, 1);
  });

  testWidgets('it is the pet: it shows its hunger and a tap cares for it', (
    tester,
  ) async {
    var asked = 0;
    await pump(
      tester,
      onAsk: () => asked++,
      pet: PetCare(
        fedAt: harness.now.subtract(const Duration(days: 3)),
        wateredAt: harness.now,
      ),
    );
    expect(
      tester
          .widget<CompanionOrb>(
            find.descendant(of: ask(), matching: find.byType(CompanionOrb)),
          )
          .state,
      CompanionState.hungry,
    );
    // The bubble still talks to زاد.
    await tester.tap(find.byKey(const ValueKey<String>('house-ask-bubble')));
    expect(asked, 1);
    await tester.tap(ask());
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(CompanionCareSheet), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('pet-feed')), findsOneWidget);
    expect(asked, 1);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });

  test('the sky follows the hour', () {
    expect(HouseSky.at(12), HouseSky.day);
    expect(HouseSky.at(18), HouseSky.sunset);
    expect(HouseSky.at(23), HouseSky.night);
    expect(HouseSky.at(3), HouseSky.night);
  });
}
