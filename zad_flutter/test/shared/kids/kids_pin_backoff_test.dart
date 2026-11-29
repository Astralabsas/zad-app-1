// The PIN's guessing delay: short for the first misses, then 30 s doubling to
// 15 min, kept across restarts, and a wrong guess during a lock is not even
// checked.

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';

void main() {
  late Directory dir;
  late ZadLocalStore store;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zad_pin');
    Hive.init(dir.path);
    store = await ZadLocalStore.open();
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  test('the delay grows after five misses and is capped', () {
    expect(KidsModeController.backoffFor(1).inMilliseconds, 1500);
    expect(KidsModeController.backoffFor(4).inMilliseconds, 1500);
    expect(KidsModeController.backoffFor(5).inSeconds, 30);
    expect(KidsModeController.backoffFor(6).inSeconds, 60);
    expect(KidsModeController.backoffFor(20).inSeconds, 900);
  });

  test(
    'misses count, a lock refuses even the right PIN, success clears',
    () async {
      final c = ProviderContainer(
        overrides: [localStoreProvider.overrideWithValue(store)],
      );
      addTearDown(c.dispose);
      final kids = c.read(kidsModeProvider.notifier)..setPin('1234');
      // setPin is fire-and-forget; let the box take it.
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(kids.verify('1234'), isTrue);
      expect(kids.verify('0000'), isFalse);
      // Locked a beat: the right PIN is refused until it passes.
      expect(kids.backoffRemaining, greaterThan(Duration.zero));
      expect(kids.verify('1234'), isFalse);
      await Future<void>.delayed(const Duration(milliseconds: 1600));
      expect(kids.verify('1234'), isTrue);
      expect(kids.backoffRemaining, Duration.zero);
    },
  );
}
