import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/companion/application/fourth_wall.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';

void main() {
  final l10n = zadL10nArabic;
  var now = DateTime(2026, 11, 30, 12);
  var allowed = true;

  ZadFourthWall make({int seed = 1}) => ZadFourthWall(
    allowed: () => allowed,
    clock: () => now,
    random: math.Random(seed),
  );

  setUp(() {
    now = DateTime(2026, 11, 30, 12);
    allowed = true;
  });

  String? tap(ZadFourthWall w, {int count = 5, bool reduced = false}) =>
      w.lineFor(
        FourthWallEvent.repeatedPetTap,
        l10n: l10n,
        count: count,
        reducedMotion: reduced,
      );

  test('repeated taps: nothing under five, a line from five', () {
    final w = make();
    expect(tap(w, count: 4), isNull);
    expect(tap(w), isNotNull);
  });

  test('gap: a second line inside 90 seconds is held back', () {
    final w = make();
    expect(tap(w), isNotNull);
    now = now.add(const Duration(seconds: 89));
    expect(tap(w), isNull);
    now = now.add(const Duration(seconds: 1));
    expect(tap(w), isNotNull);
  });

  test('one voice at a time: a speaker holds the others for a line', () {
    final w = make();
    final pet = Object();
    w.hold(pet);
    expect(w.takenFrom(null), isTrue);
    expect(w.takenFrom(pet), isFalse);
    expect(tap(w), isNull);
    expect(
      w.lineFor(FourthWallEvent.petMoved, l10n: l10n, speaker: pet),
      isNotNull,
    );
    now = now.add(ZadFourthWall.lineTime);
    expect(w.takenFrom(null), isFalse);
    // The scene's own line holds the pet the same way.
    now = now.add(ZadFourthWall.minGap);
    expect(tap(w), isNotNull);
    expect(w.takenFrom(pet), isTrue);
  });

  test('max three a session, across events', () {
    final w = make();
    for (var i = 0; i < 3; i++) {
      expect(w.lineFor(FourthWallEvent.longIdle, l10n: l10n), isNotNull);
      now = now.add(const Duration(minutes: 5));
    }
    expect(w.lineFor(FourthWallEvent.pointAtAction, l10n: l10n), isNull);
    expect(w.spoken, 3);
  });

  test('a line never repeats the last one of its event', () {
    for (var seed = 0; seed < 20; seed++) {
      final w = make(seed: seed);
      final a = w.lineFor(FourthWallEvent.longIdle, l10n: l10n);
      now = now.add(const Duration(minutes: 5));
      final b = w.lineFor(FourthWallEvent.longIdle, l10n: l10n);
      expect(b, isNot(a));
      now = DateTime(2026, 11, 30, 12);
    }
  });

  test('off flag, reduced motion and kids mode (allowed false) are silent', () {
    final w = make();
    allowed = false;
    expect(tap(w), isNull);
    allowed = true;
    expect(tap(w, reduced: true), isNull);
    // Silence did not use up the gap or the cap.
    expect(tap(w), isNotNull);
  });

  test('away: six hours to two days, in hours or as a day', () {
    String? away(int h) => make().lineFor(
      FourthWallEvent.awayHours,
      l10n: l10n,
      away: Duration(hours: h),
    );
    expect(away(5), isNull);
    expect(away(7), contains('7'));
    expect(away(30), isNotNull);
    expect(away(48), isNull);
  });

  test('the clock: the small hours and dawn speak, the day does not', () {
    String? at(int h) =>
        make().lineFor(FourthWallEvent.clockHour, l10n: l10n, hour: h);
    expect(at(2), contains('2'));
    expect(at(5), isNotNull);
    for (final h in <int>[7, 12, 18, 23]) {
      expect(at(h), isNull);
    }
  });

  test('paywall: not held by the gap or cap, still silenced by off', () {
    final w = make();
    for (var i = 0; i < 3; i++) {
      expect(w.lineFor(FourthWallEvent.longIdle, l10n: l10n), isNotNull);
      now = now.add(const Duration(minutes: 5));
    }
    final line = w.lineFor(FourthWallEvent.paywall, l10n: l10n, name: 'زادو');
    expect(line, isNotNull);
    expect(line, isNot(matches(RegExp(r'\d'))));
    allowed = false;
    expect(w.lineFor(FourthWallEvent.paywall, l10n: l10n), isNull);
  });

  test('the game invite never speaks in the quiet hours', () {
    for (var hour = 0; hour < 24; hour++) {
      final line = make().lineFor(
        FourthWallEvent.gameInvite,
        l10n: l10n,
        hour: hour,
      );
      expect(line == null, hour < 7 || hour >= 23, reason: '$hour');
    }
  });

  test('no line carries an emoji', () {
    final emoji = RegExp(
      r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}]',
      unicode: true,
    );
    for (final e in FourthWallEvent.values) {
      for (var seed = 0; seed < 6; seed++) {
        final line = make(seed: seed).lineFor(
          e,
          l10n: l10n,
          name: 'زادو',
          count: 9,
          away: const Duration(hours: 10),
          // The invite is silent at night.
          hour: e == FourthWallEvent.gameInvite ? 12 : 2,
        );
        expect(line, isNotNull);
        expect(line, isNot(matches(emoji)));
      }
    }
  });

  group('provider', () {
    late Directory dir;
    late Box<String> device;

    setUpAll(() async {
      dir = Directory.systemTemp.createTempSync('fw_');
      Hive.init(dir.path);
      device = await Hive.openBox<String>('fw_device');
    });

    ProviderContainer container({bool kids = false}) {
      final c = ProviderContainer(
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
          kidsModeActiveProvider.overrideWithValue(kids),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    setUp(() => device.clear());

    test('on by default, off persists, kids mode silences', () async {
      final c = container();
      expect(c.read(fourthWallEnabledProvider), isTrue);
      expect(
        c
            .read(zadFourthWallProvider)
            .lineFor(FourthWallEvent.longIdle, l10n: l10n),
        isNotNull,
      );
      c.read(fourthWallEnabledProvider.notifier).set(enabled: false);
      expect(device.get('fourth_wall_enabled'), 'false');
      expect(container().read(fourthWallEnabledProvider), isFalse);
      expect(
        c
            .read(zadFourthWallProvider)
            .lineFor(FourthWallEvent.pointAtAction, l10n: l10n),
        isNull,
      );
      await device.clear();
      expect(
        container(kids: true)
            .read(zadFourthWallProvider)
            .lineFor(FourthWallEvent.longIdle, l10n: l10n),
        isNull,
      );
    });
  });
}
