import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_anim_icon.dart';
import 'package:zad/core/design/components/zad_idle_motion.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/auth/application/session_controller.dart';
import 'package:zad/shared/companion/application/fourth_wall.dart';
import 'package:zad/shared/companion/application/pet_care_controller.dart';
import 'package:zad/shared/companion/data/companion_remote.dart';
import 'package:zad/shared/companion/data/game_reward_remote.dart';
import 'package:zad/shared/companion/domain/pet_care.dart';
import 'package:zad/shared/companion/domain/pet_meal.dart';
import 'package:zad/shared/companion/presentation/companion_pet.dart';
import 'package:zad/shared/companion/presentation/pet_ball_game.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/orb/application/orb_accessory_controller.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/orb/domain/orb_accessory.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';
import 'package:zad/shared/settings/application/settings_controller.dart';
import 'package:zad/shared/settings/domain/account_settings.dart';

import 'companion_fakes.dart';

class _NoAccessory extends OrbAccessoryController {
  @override
  OrbAccessory build() => OrbAccessory.none;
}

class _Settings extends SettingsController {
  new({required this.petCalls});
  final bool petCalls;
  @override
  SettingsView build() =>
      SettingsView(settings: AccountSettings(petCallsEnabled: petCalls));
}

class _NoWire implements GameRewardClient {
  @override
  Future<Object?> rpc(String fn, Map<String, Object?> params) async => null;
}

void main() {
  late Directory dir;
  late Box<String> device;
  var run = 0;
  // Noon in UTC: daytime in every market the tests might fall back to.
  var now = DateTime.utc(2026, 10, 13, 12);
  // The fourth wall's own clock (its gap and its «one voice»).
  var wallNow = now;

  setUpAll(tzdata.initializeTimeZones);

  setUp(() async {
    run++;
    now = DateTime.utc(2026, 10, 13, 12);
    wallNow = now;
    CompanionHeaderPet.resetNudge();
    dir = await Directory.systemTemp.createTemp('zad_pet');
    Hive.init(dir.path);
    device = await Hive.openBox<String>('device$run');
  });

  // No Hive.close here: the pet's writes were queued inside the widget
  // test's fake clock, and closing would wait on them forever. Each run has
  // its own box in its own temp dir.
  tearDownAll(() => dir.delete(recursive: true).ignore());

  Future<ProviderContainer> pump(
    WidgetTester tester,
    Widget child, {
    bool? petCalls,
  }) async {
    final container = ProviderContainer(
      overrides: [
        if (petCalls != null)
          settingsControllerProvider.overrideWith(
            () => _Settings(petCalls: petCalls),
          ),
        localStoreProvider.overrideWithValue(
          ZadLocalStore(
            outbox: device,
            transactions: device,
            documents: device,
            chat: device,
            inventory: device,
            shopping: device,
            pharmacy: device,
            subscriptions: device,
            device: device,
          ),
        ),
        sessionControllerProvider.overrideWith(SignedIn.new),
        companionRemoteProvider.overrideWithValue(
          FakeCompanionRemote(statusJson()),
        ),
        orbAccessoryProvider.overrideWith(_NoAccessory.new),
        petClockProvider.overrideWithValue(() => now),
        fourthWallClockProvider.overrideWithValue(() => wallNow),
        accountTimeZoneProvider.overrideWithValue('Africa/Cairo'),
        adsAllowedProvider.overrideWithValue(false),
        kidsModeActiveProvider.overrideWithValue(false),
        gameRewardRepositoryProvider.overrideWithValue(
          GameRewardRepository(_NoWire()),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: child),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    return container;
  }

  testWidgets('a newborn on the header is hungry and says so, quietly', (
    tester,
  ) async {
    await pump(
      tester,
      const Align(alignment: Alignment.topLeft, child: CompanionHeaderPet()),
    );
    final orb = tester.widget<CompanionOrb>(find.byType(CompanionOrb));
    expect(orb.state, CompanionState.hungry);
    expect(
      find.byWidgetPredicate(
        (w) => w is ZadAnimIcon && w.kind == ZadAnimKind.apple,
      ),
      findsOneWidget,
    );
    // The unprompted bubble shows, then goes by itself.
    expect(find.byKey(const ValueKey<String>('pet-header-bubble')), findsOne);
    await tester.pump(const Duration(seconds: 6));
    expect(
      find.byKey(const ValueKey<String>('pet-header-bubble')),
      findsNothing,
    );
  });

  testWidgets('a tap: it hops and talks; a second opens the care sheet', (
    tester,
  ) async {
    // ZAD_PLAN ٥.١: the first tap is the pet answering, from its state.
    final container = await pump(
      tester,
      const Align(alignment: Alignment.topLeft, child: CompanionHeaderPet()),
    );
    // Let the unprompted bubble go first.
    await tester.pump(const Duration(seconds: 6));
    final bubble = find.byKey(const ValueKey<String>('pet-header-bubble'));
    expect(bubble, findsNothing);

    await tester.tap(find.byType(CompanionOrb));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.byType(CompanionCareSheet), findsNothing);
    expect(bubble, findsOneWidget);
    // Mid-hop it is off the ground.
    final lifted = tester.getTopLeft(find.byType(CompanionOrb)).dy;
    await tester.pump(const Duration(milliseconds: 600));
    expect(
      tester.getTopLeft(find.byType(CompanionOrb)).dy,
      greaterThan(lifted),
    );

    await tester.tap(find.byType(CompanionOrb));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(CompanionCareSheet), findsOneWidget);
    expect(find.text('الشبع'), findsOneWidget);

    final before = container.read(petCareProvider)!.fullness(now);
    await tester.tap(find.byKey(const ValueKey<String>('pet-feed')));
    await tester.pump();
    final after = container.read(petCareProvider)!.fullness(now);
    expect(after, closeTo(before + PetCare.serving, 0.001));
    final line = tester.widget<Text>(
      // The switcher still holds the old line on its way out.
      find.byKey(const ValueKey<String>('pet-line')).last,
    );
    expect(PetLinesSamples.fed, contains(line.data));

    // Stored under the account, so a restart finds it fed.
    final stored = PetCare.fromJson(jsonDecode(device.get('pet_care_user-1')!));
    expect(stored!.fullness(now), closeTo(after, 0.001));

    // Fed and watered on the same day: the streak starts.
    await tester.tap(find.byKey(const ValueKey<String>('pet-water')));
    await tester.pump();
    expect(container.read(petCareProvider)!.careStreak, 1);
    await tester.pump(const Duration(seconds: 2));
    expect(find.byKey(const ValueKey<String>('pet-care-streak')), findsOne);
  });

  testWidgets('a pet already full says so and nothing changes', (tester) async {
    final container = await pump(tester, const CompanionCareSheet());
    container.read(petCareProvider.notifier)
      ..feed()
      ..feed();
    final full = container.read(petCareProvider)!;
    expect(full.fullness(now), greaterThanOrEqualTo(0.95));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('pet-feed')));
    await tester.pump();
    expect(container.read(petCareProvider), same(full));
    final line = tester.widget<Text>(
      // The switcher still holds the old line on its way out.
      find.byKey(const ValueKey<String>('pet-line')).last,
    );
    expect(PetLinesSamples.full, contains(line.data));
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('the floating pet is dragged and stays where it was left', (
    tester,
  ) async {
    await pump(tester, const CompanionFloatingPet());
    final drag = find.byKey(const ValueKey<String>('pet-floating-drag'));
    final before = tester.getCenter(drag);
    // It starts in the top corner on the end side (left, read right to left),
    // at most a fifth tucked past the edge: its face stays on screen.
    final box = tester.getRect(drag);
    expect(box.left, greaterThanOrEqualTo(-0.2 * box.width - 1));
    expect(box.left, lessThanOrEqualTo(0));
    expect(box.top, 0);
    await tester.drag(drag, const Offset(500, 250));
    await tester.pump(const Duration(seconds: 6));
    final after = tester.getCenter(drag);
    // Parked on the nearer side, at the height it was left.
    expect(after.dx, greaterThan(600));
    expect(after.dy, greaterThan(before.dy + 200));
    // Kept for the next launch, and there it wins over the resting corner.
    expect(device.get(CompanionFloatingPet.positionKey), startsWith('1.000,'));
    await tester.pumpWidget(const SizedBox());
    await pump(tester, const CompanionFloatingPet());
    expect(tester.getCenter(drag).dy, greaterThan(before.dy + 200));
  });

  testWidgets('with reduced motion the floating pet holds still', (
    tester,
  ) async {
    ZadIdleMotion.loops = true;
    addTearDown(() => ZadIdleMotion.loops = false);
    await pump(
      tester,
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: CompanionFloatingPet(),
      ),
    );
    // Past the first bubble: nothing is left ticking.
    await tester.pump(const Duration(seconds: 6));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.hasRunningAnimations, isFalse);
  });

  group('an invite to play', () {
    const bubble = ValueKey<String>('pet-header-bubble');
    final l = zadL10nArabic;
    final invites = <String>[
      l.fourthWallGameInvite1,
      l.fourthWallGameInvite2,
      l.fourthWallGameInvite3,
    ];

    Finder invite() =>
        find.byWidgetPredicate((w) => w is Text && invites.contains(w.data));

    Future<void> open(WidgetTester tester, {bool calls = true}) async {
      CompanionHeaderPet.resetNudge();
      unawaited(device.put(CompanionHeaderPet.micHintKey, 'true'));
      unawaited(device.delete('fourth_wall_enabled'));
      // Back from a day away it says that instead: not this test's matter.
      unawaited(device.delete(CompanionHeaderPet.lastSeenKey));
      unawaited(
        device.put(
          'pet_care_user-1',
          jsonEncode(PetCare(fedAt: now, wateredAt: now).toJson()),
        ),
      );
      await tester.pumpWidget(const SizedBox());
      await pump(
        tester,
        const Align(alignment: Alignment.topLeft, child: CompanionHeaderPet()),
        petCalls: calls,
      );
    }

    testWidgets('once a day, and a tap opens the games', (tester) async {
      var opened = 0;
      ZadScreens.showGamesHub = (_) async => opened++;
      await open(tester);
      expect(invite(), findsOneWidget);
      await tester.tap(find.byKey(bubble));
      await tester.pump();
      expect(opened, 1);

      // Later the same day: quiet.
      await tester.pump(const Duration(seconds: 6));
      now = now.add(const Duration(hours: 2));
      wallNow = now;
      await open(tester);
      expect(invite(), findsNothing);

      // The next day: again.
      await tester.pump(const Duration(seconds: 6));
      now = now.add(const Duration(days: 1));
      wallNow = now;
      await open(tester);
      expect(invite(), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
    });

    testWidgets('not with the pet calls switched off', (tester) async {
      await open(tester, calls: false);
      expect(invite(), findsNothing);
      await tester.pump(const Duration(seconds: 6));
    });

    testWidgets('not in the quiet hours', (tester) async {
      // 23:30 in Cairo.
      now = DateTime.utc(2026, 10, 13, 20, 30);
      wallNow = now;
      await open(tester);
      expect(invite(), findsNothing);
      await tester.pump(const Duration(seconds: 6));
    });
  });

  group('alive over Home', () {
    const body = ValueKey<String>('pet-floating-body');
    const bubble = ValueKey<String>('pet-header-bubble');

    String said(WidgetTester tester) => tester
        .widget<Text>(
          find.descendant(of: find.byKey(bubble), matching: find.byType(Text)),
        )
        .data!;

    CompanionOrb orb(WidgetTester tester) =>
        tester.widget<CompanionOrb>(find.byType(CompanionOrb));

    double aside(WidgetTester tester) =>
        tester.widget<Transform>(find.byKey(body)).transform.getTranslation().x;

    Future<ProviderContainer> alive(
      WidgetTester tester, {
      bool still = false,
    }) async {
      ZadIdleMotion.loops = true;
      addTearDown(() => ZadIdleMotion.loops = false);
      unawaited(device.put(CompanionHeaderPet.micHintKey, 'true'));
      unawaited(device.delete('fourth_wall_enabled'));
      final container = await pump(
        tester,
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: still),
            child: const CompanionFloatingPet(),
          ),
        ),
      );
      // The opening bubble goes by itself.
      await tester.pump(const Duration(seconds: 7));
      expect(find.byKey(bubble), findsNothing);
      return container;
    }

    Future<void> leave(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 10));
    }

    testWidgets('its eyes go to the touch and come back', (tester) async {
      await alive(tester);
      expect(orb(tester).gaze, Offset.zero);
      await tester.tapAt(const Offset(700, 5));
      await tester.pump();
      expect(orb(tester).gaze.dx, greaterThan(0));
      expect(orb(tester).gaze.dy, lessThan(0));
      await tester.pump(const Duration(seconds: 2));
      expect(orb(tester).gaze, Offset.zero);
      await leave(tester);
    });

    testWidgets('left alone it speaks and knocks; later it hides and comes '
        'back with a word', (tester) async {
      await alive(tester);
      // Past the engine's gap, whatever was said on opening.
      wallNow = now.add(const Duration(minutes: 2));
      // 7s already passed: this lands a second after the quiet is up.
      await tester.pump(const Duration(seconds: 34));
      final l = zadL10nArabic;
      expect(<String>[
        l.fourthWallLongIdle1,
        l.fourthWallLongIdle2,
        l.fourthWallLongIdle3,
      ], contains(said(tester)));
      await tester.pump(const Duration(seconds: 7));
      wallNow = now.add(const Duration(minutes: 5));
      await tester.pump(const Duration(milliseconds: 32500));
      await tester.pump(const Duration(milliseconds: 400));
      // Gone past the side, and quiet while it is.
      expect(aside(tester).abs(), greaterThan(40));
      expect(find.byKey(bubble), findsNothing);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(aside(tester), 0);
      expect(<String>[
        l.fourthWallPeek1,
        l.fourthWallPeek2,
        l.fourthWallPeek3,
      ], contains(said(tester)));
      await leave(tester);
    });

    testWidgets('moved by a finger, it says so', (tester) async {
      await alive(tester);
      await tester.drag(
        find.byKey(const ValueKey<String>('pet-floating-drag')),
        const Offset(200, -200),
      );
      await tester.pump(const Duration(milliseconds: 100));
      final l = zadL10nArabic;
      expect(<String>[
        l.fourthWallPetMoved1,
        l.fourthWallPetMoved2,
        l.fourthWallPetMoved3,
      ], contains(said(tester)));
      await leave(tester);
    });

    testWidgets('quiet while the scene Zado is talking', (tester) async {
      final container = await alive(tester);
      container.read(zadFourthWallProvider).hold(Object());
      await tester.tap(find.byType(CompanionOrb));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(bubble), findsNothing);
      await leave(tester);
    });

    testWidgets('reduced motion: no gaze, no knock, no word', (tester) async {
      await alive(tester, still: true);
      await tester.tapAt(const Offset(700, 50));
      await tester.pump();
      expect(orb(tester).gaze, Offset.zero);
      await tester.pump(CompanionFloatingPet.idleAfter * 2);
      expect(find.byKey(bubble), findsNothing);
      expect(aside(tester), 0);
      expect(tester.hasRunningAnimations, isFalse);
      await leave(tester);
    });
  });

  testWidgets('the first bubble sends to the mic, once, and a tap opens it', (
    tester,
  ) async {
    var opened = 0;
    await pump(
      tester,
      Align(
        alignment: Alignment.topLeft,
        child: CompanionHeaderPet(onOpenVoice: () => opened++),
      ),
    );
    final bubble = find.byKey(const ValueKey<String>('pet-header-bubble'));
    expect(
      find.descendant(of: bubble, matching: find.textContaining('ضيف مصروف')),
      findsOne,
    );
    expect(device.get(CompanionHeaderPet.micHintKey), 'true');
    // The bubble is fully on screen, not cut by the left edge.
    expect(tester.getRect(bubble).left, greaterThanOrEqualTo(0));
    await tester.tap(bubble);
    await tester.pump();
    expect(opened, 1);
  });

  testWidgets('the mic bubble is not said again once seen', (tester) async {
    unawaited(device.put(CompanionHeaderPet.micHintKey, 'true'));
    await pump(
      tester,
      Align(
        alignment: Alignment.topLeft,
        child: CompanionHeaderPet(onOpenVoice: () {}),
      ),
    );
    expect(find.textContaining('ضيف مصروف'), findsNothing);
  });

  testWidgets('the ball game counts catches and cheers the pet up', (
    tester,
  ) async {
    final container = await pump(
      tester,
      PetBallGame(name: 'زادو', rng: math.Random(1)),
    );
    expect(container.read(petCareProvider)!.joy(now), 0);
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byKey(const ValueKey<String>('pet-game-ball')));
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey<String>('pet-game-score')))
          .data,
      '3',
    );
    await tester.pump(const Duration(seconds: PetBallGame.seconds + 1));
    expect(find.byKey(const ValueKey<String>('pet-game-ball')), findsNothing);
    expect(find.byKey(const ValueKey<String>('game-again')), findsOne);
    // The round ends with a pat.
    expect(container.read(petCareProvider)!.joy(now), greaterThan(0.9));
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('what is caught is always a ball, never a racket or a star', (
    tester,
  ) async {
    await pump(tester, PetBallGame(name: 'زادو', rng: math.Random(1)));
    final ball = find.byKey(const ValueKey<String>('pet-game-ball'));
    for (var i = 0; i < 6; i++) {
      final icon = tester.widget<Icon>(
        find.descendant(of: ball, matching: find.byType(Icon)),
      );
      expect(<IconData>[
        Icons.sports_soccer,
        Icons.sports_basketball,
        Icons.sports_volleyball,
        Icons.sports_baseball,
      ], contains(icon.icon));
      await tester.tap(ball);
      await tester.pump(const Duration(milliseconds: 300));
    }
    await tester.pump(const Duration(seconds: PetBallGame.seconds + 1));
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets("back after ten hours: it says so, from the phone's last sight", (
    tester,
  ) async {
    // ZAD_PLAN ٥.٢: the fourth wall, from real data.
    // Real I/O: outside the widget test's fake clock.
    await tester.runAsync(
      () => device.put(
        CompanionHeaderPet.lastSeenKey,
        now.subtract(const Duration(hours: 10)).toIso8601String(),
      ),
    );
    await pump(
      tester,
      const Align(alignment: Alignment.topLeft, child: CompanionHeaderPet()),
    );
    final bubble = find.byKey(const ValueKey<String>('pet-header-bubble'));
    expect(bubble, findsOne);
    expect(
      find.descendant(of: bubble, matching: find.textContaining('10 ساعة')),
      findsOne,
    );
    // And it remembers this sight for next time.
    expect(device.get(CompanionHeaderPet.lastSeenKey), now.toIso8601String());
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('five quick taps: it talks back instead of opening the sheet', (
    tester,
  ) async {
    await pump(
      tester,
      const Align(alignment: Alignment.topLeft, child: CompanionHeaderPet()),
    );
    await tester.pump(const Duration(seconds: 6));
    // Five taps, a tenth of a second apart: poking, not asking.
    for (var i = 0; i < 5; i++) {
      await tester.tap(find.byType(CompanionOrb));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(CompanionCareSheet), findsNothing);
    final bubble = find.byKey(const ValueKey<String>('pet-header-bubble'));
    expect(bubble, findsOne);
    final said = find.descendant(of: bubble, matching: find.byType(Text));
    expect(
      tester.widgetList<Text>(said).map((t) => t.data).join(),
      anyOf(
        zadL10nArabic.fourthWallRepeatedPetTap1,
        zadL10nArabic.fourthWallRepeatedPetTap2,
        zadL10nArabic.fourthWallRepeatedPetTap3,
      ),
    );
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('more taps in the burst do not open the sheet either', (
    tester,
  ) async {
    await pump(
      tester,
      const Align(alignment: Alignment.topLeft, child: CompanionHeaderPet()),
    );
    await tester.pump(const Duration(seconds: 6));
    for (var i = 0; i < 9; i++) {
      await tester.tap(find.byType(CompanionOrb));
      await tester.pump(const Duration(milliseconds: 150));
    }
    expect(find.byType(CompanionCareSheet), findsNothing);
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('an expense dropped on the pet is logged and eaten', (
    tester,
  ) async {
    // ZAD_PLAN ٥.٣: drag a card onto رفيق زاد.
    var logged = 0;
    final container = await pump(
      tester,
      Column(
        children: <Widget>[
          const CompanionHeaderPet(),
          const SizedBox(height: 200),
          Draggable<PetMeal>(
            data: PetMeal(label: 'كارفور', log: () => logged++),
            feedback: const Text('🍽️'),
            child: const SizedBox.square(
              key: ValueKey<String>('meal'),
              dimension: 60,
              child: ColoredBox(color: Colors.amber),
            ),
          ),
        ],
      ),
    );
    await tester.pump(const Duration(seconds: 6));
    final fedBefore = container.read(petCareProvider)!.fedAt;
    now = now.add(const Duration(hours: 1));

    final from = tester.getCenter(find.byKey(const ValueKey<String>('meal')));
    final to = tester.getCenter(find.byType(CompanionOrb));
    final g = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 50));
    for (var i = 1; i <= 10; i++) {
      await g.moveTo(Offset.lerp(from, to, i / 10)!);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await tester.pump(const Duration(milliseconds: 100));

    expect(logged, 1);
    expect(container.read(petCareProvider)!.fedAt.isAfter(fedBefore), isTrue);
    final bubble = find.byKey(const ValueKey<String>('pet-header-bubble'));
    expect(
      find.descendant(of: bubble, matching: find.textContaining('اتسجّل')),
      findsOne,
    );
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('floating, its bubble stands beside it, not over what is above', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pump(tester, const CompanionFloatingPet());
    await tester.pump(const Duration(milliseconds: 600));
    final bubble = tester.getRect(
      find.byKey(const ValueKey<String>('pet-header-bubble')),
    );
    final pet = tester.getRect(find.byType(CompanionOrb));
    // Level with its feet: nothing of it rises past the pet's own top.
    expect(bubble.top, greaterThanOrEqualTo(pet.top));
    expect(bubble.bottom, lessThanOrEqualTo(pet.bottom + 1));
    expect(bubble.left, greaterThanOrEqualTo(0));
    expect(bubble.right, lessThanOrEqualTo(360));
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('signed out: no pet at all', (tester) async {
    final container = ProviderContainer(
      overrides: [
        localStoreProvider.overrideWithValue(
          ZadLocalStore(
            outbox: device,
            transactions: device,
            documents: device,
            chat: device,
            inventory: device,
            shopping: device,
            pharmacy: device,
            subscriptions: device,
            device: device,
          ),
        ),
        sessionControllerProvider.overrideWith(_SignedOut.new),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: Scaffold(body: CompanionHeaderPet())),
      ),
    );
    await tester.pump();
    expect(find.byType(CompanionOrb), findsNothing);
  });
}

class _SignedOut extends SessionController {
  @override
  String? build() => null;
}

/// Every line [PetLines.fed] can say.
abstract final class PetLinesSamples {
  static final Set<String> fed = PetLines.lines(zadL10nArabic.petLinesFed)
      .toSet();
  static final Set<String> full = PetLines.lines(zadL10nArabic.petLinesFull)
      .toSet();
}
