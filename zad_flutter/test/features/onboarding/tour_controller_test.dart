// The guided tour is shown once per phone, after the first steps, never in
// kids mode and never without a signed-in account.

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/features/onboarding/application/first_steps_controller.dart';
import 'package:zad/features/onboarding/application/tour_controller.dart';
import 'package:zad/shared/auth/application/session_controller.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';

class _SignedIn extends SessionController {
  @override
  String? build() => 'u';
}

class _SignedOut extends SessionController {
  @override
  String? build() => null;
}

void main() {
  late Directory dir;
  late ZadLocalStore store;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zad_tour_test');
    Hive.init(dir.path);
    store = await ZadLocalStore.open();
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  ProviderContainer fresh({bool signedIn = true, bool kids = false}) =>
      ProviderContainer(
        overrides: [
          localStoreProvider.overrideWithValue(store),
          sessionControllerProvider.overrideWith(
            signedIn ? _SignedIn.new : _SignedOut.new,
          ),
          kidsModeActiveProvider.overrideWithValue(kids),
        ],
      );

  test('a new phone has no tour due', () {
    final container = fresh();
    addTearDown(container.dispose);
    expect(container.read(tourDueProvider), isFalse);
  });

  test('finishing the first steps arms the tour', () async {
    final container = fresh();
    addTearDown(container.dispose);
    container.read(firstStepsControllerProvider.notifier).arm();
    container.read(firstStepsControllerProvider.notifier).finish();

    expect(container.read(tourDueProvider), isTrue);
    await pumpEventQueue();
    expect(store.device.get('tour_due'), 'true');
  });

  test('an armed tour survives a restart until it is shown', () async {
    final first = fresh();
    first.read(tourControllerProvider.notifier).arm();
    first.dispose();
    await pumpEventQueue();

    final next = fresh();
    addTearDown(next.dispose);
    expect(next.read(tourDueProvider), isTrue);
  });

  test('once shown, it is never armed again on this phone', () async {
    final first = fresh();
    first.read(tourControllerProvider.notifier).arm();
    first.read(tourControllerProvider.notifier).markSeen();
    expect(first.read(tourDueProvider), isFalse);
    first.read(tourControllerProvider.notifier).arm();
    expect(first.read(tourDueProvider), isFalse);
    first.dispose();
    await pumpEventQueue();

    expect(store.device.get('tour_seen'), 'true');
    expect(store.device.get('tour_due'), isNull);

    final next = fresh();
    addTearDown(next.dispose);
    expect(next.read(tourDueProvider), isFalse);
  });

  test('armed but not finished is not seen: it stays due', () async {
    final first = fresh();
    first.read(tourControllerProvider.notifier).arm();
    await pumpEventQueue();
    expect(store.device.get('tour_seen'), isNull);
    expect(first.read(tourDueProvider), isTrue);
    first.dispose();

    // Killed mid-tour: next launch it is still due.
    final next = fresh();
    addTearDown(next.dispose);
    expect(next.read(tourDueProvider), isTrue);
    next.read(tourControllerProvider.notifier).markSeen();
    expect(next.read(tourDueProvider), isFalse);
  });

  test('never in kids mode', () {
    final container = fresh(kids: true);
    addTearDown(container.dispose);
    container.read(tourControllerProvider.notifier).arm();
    expect(container.read(tourControllerProvider), isTrue);
    expect(container.read(tourDueProvider), isFalse);
  });

  test('never without a signed-in account', () {
    final container = fresh(signedIn: false);
    addTearDown(container.dispose);
    container.read(tourControllerProvider.notifier).arm();
    expect(container.read(tourDueProvider), isFalse);
  });
}
