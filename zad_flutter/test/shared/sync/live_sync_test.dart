// A change on the server reaches the open screens — once per burst, and only
// screens that are already built.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/shared/brain/application/memory_controller.dart';
import 'package:zad/shared/brain/data/home_signals_controller.dart';
import 'package:zad/shared/brain/data/memory_repository.dart';
import 'package:zad/shared/brain/domain/home_signals.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/notifications/application/notifications_controller.dart';
import 'package:zad/shared/pharmacy/application/pharmacy_controller.dart';
import 'package:zad/shared/sync/live_sync.dart';

import '../../support/quiet_household.dart';

class _Changes implements LiveChanges {
  final List<String> watched = <String>[];
  final List<StreamController<String>> streams = <StreamController<String>>[];
  int cancelled = 0;

  StreamController<String> get last => streams.last;

  final List<String?> families = <String?>[];

  @override
  Stream<String> watch(String userId, {String? familyId}) {
    watched.add(userId);
    families.add(familyId);
    final c = StreamController<String>(onCancel: () => cancelled++);
    streams.add(c);
    return c.stream;
  }
}

class _CountingNotifications extends NotificationsController {
  int refreshes = 0;

  @override
  NotificationsView build() => const NotificationsView(items: []);

  @override
  Future<void> refresh({bool force = false}) async => refreshes++;
}

class _CountingPharmacy extends QuietPharmacy {
  int refreshes = 0;

  @override
  Future<void> refresh() async => refreshes++;
}

class _CountingHomeSignals extends HomeSignalsController {
  int refreshes = 0;

  @override
  HomeSignals? build() => null;

  @override
  Future<void> refresh({bool force = false}) async => refreshes++;
}

class _CountingFamily extends FamilyController {
  int refreshes = 0;

  @override
  FamilyView build() => const FamilyView(status: NoFamily(), userId: 'u');

  @override
  Future<void> refresh() async => refreshes++;
}

class _CountingMemory extends MemoryController {
  int refreshes = 0;

  @override
  MemoryView build() => const MemoryView(snapshot: MemorySnapshot());

  @override
  Future<void> refresh() async => refreshes++;
}

void main() {
  // testWidgets for its fake clock: tester.pump moves time, timers included.
  testWidgets('a burst on one table is one refresh, after it settles', (
    tester,
  ) async {
    final changes = _Changes();
    final heard = <String>[];
    final sync = LiveSync(changes: changes, onChange: (t) async => heard.add(t))
      ..start('u');

    // A receipt writes several pantry rows in a moment.
    for (var i = 0; i < 5; i++) {
      changes.last.add('zad_inventory');
      await tester.pump(const Duration(milliseconds: 200));
    }
    changes.last.add('zad_transactions');
    await tester.pump();
    expect(heard, isEmpty, reason: 'still settling');

    await tester.pump(const Duration(seconds: 1));
    expect(heard, <String>['zad_inventory', 'zad_transactions']);
    unawaited(sync.stop());
    await tester.pump();
  });

  testWidgets('stopping drops what was gathered and leaves the channel', (
    tester,
  ) async {
    final changes = _Changes();
    final heard = <String>[];
    final sync = LiveSync(changes: changes, onChange: (t) async => heard.add(t))
      ..start('u');
    changes.last.add('zad_transactions');
    await tester.pump();
    unawaited(sync.stop());
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(heard, isEmpty);
    expect(changes.cancelled, 1);
    expect(sync.isRunning, isFalse);
  });

  testWidgets('the same account once; another account replaces it', (
    tester,
  ) async {
    final changes = _Changes();
    final sync = LiveSync(changes: changes, onChange: (_) async {})
      ..start('a')
      ..start('a');
    expect(changes.watched, <String>['a']);

    sync.start('b');
    await tester.pump();
    expect(changes.watched, <String>['a', 'b']);
    expect(changes.cancelled, 1);
    expect(sync.isRunning, isTrue, reason: 'b is still listening');
    unawaited(sync.stop());
    await tester.pump();
  });

  testWidgets('in a family the household is heard too; joining restarts it', (
    tester,
  ) async {
    final changes = _Changes();
    final sync = LiveSync(changes: changes, onChange: (_) async {})
      ..start('a')
      ..start('a', familyId: 'f')
      ..start('a', familyId: 'f');
    expect(changes.families, <String?>[null, 'f']);
    expect(changes.cancelled, 1, reason: 'the family-less channel left');

    sync.start('a');
    await tester.pump();
    expect(changes.families, <String?>[null, 'f', null], reason: 'left it');
    unawaited(sync.stop());
    await tester.pump();
  });

  testWidgets('a failing refresh does not stop the next one', (tester) async {
    final changes = _Changes();
    var calls = 0;
    final sync = LiveSync(
      changes: changes,
      onChange: (_) async {
        calls++;
        throw StateError('offline');
      },
    )..start('u');
    changes.last.add('zad_inventory');
    await tester.pump(const Duration(seconds: 2));
    changes.last.add('zad_inventory');
    await tester.pump(const Duration(seconds: 2));
    expect(calls, 2);
    unawaited(sync.stop());
    await tester.pump();
  });

  testWidgets('a stream error is swallowed without stopping sync', (
    tester,
  ) async {
    final changes = _Changes();
    final heard = <String>[];
    final sync = LiveSync(changes: changes, onChange: (t) async => heard.add(t))
      ..start('u');
    changes.last.addError(StateError('channelError'));
    await tester.pump();
    changes.last.add('zad_transactions');
    await tester.pump(const Duration(seconds: 2));
    expect(heard, <String>['zad_transactions']);
    unawaited(sync.stop());
    await tester.pump();
  });

  group('LiveChannelGuard', () {
    test('detaches once on channelError and ignores further errors', () {
      var detaches = 0;
      final logs = <String>[];
      final guard =
          LiveChannelGuard(
              onDetach: () => detaches++,
              onLog: logs.add,
            )
            ..onStatus(RealtimeSubscribeStatus.channelError, 'denied')
            ..onStatus(RealtimeSubscribeStatus.channelError, 'denied again')
            ..onStatus(RealtimeSubscribeStatus.timedOut);

      expect(guard.isDetached, isTrue);
      expect(detaches, 1);
      expect(logs.length, 1);
      expect(logs.single, contains('channelError'));
    });

    test(
      'tolerates transient timeout, resets on subscribed, then detaches',
      () {
      var detaches = 0;
      final guard = LiveChannelGuard(onDetach: () => detaches++)
        ..onStatus(RealtimeSubscribeStatus.timedOut);
      expect(guard.isDetached, isFalse);
      guard
        ..onStatus(RealtimeSubscribeStatus.subscribed)
        ..onStatus(RealtimeSubscribeStatus.timedOut);
      expect(guard.isDetached, isFalse);
      guard.onStatus(RealtimeSubscribeStatus.timedOut);
      expect(guard.isDetached, isTrue);
      expect(detaches, 1);
    });
  });

  group('refreshAfterLiveChange', () {
    late _CountingPharmacy pharmacy;
    late _CountingNotifications notifications;
    late _CountingHomeSignals homeSignals;
    late _CountingFamily family;
    late _CountingMemory memory;
    late ProviderContainer container;
    final refresher = Provider<Future<void> Function(String)>(
      (ref) =>
          (table) => refreshAfterLiveChange(ref, table),
    );

    setUp(() {
      pharmacy = _CountingPharmacy();
      notifications = _CountingNotifications();
      homeSignals = _CountingHomeSignals();
      family = _CountingFamily();
      memory = _CountingMemory();
      container = ProviderContainer(
        overrides: [
          pharmacyControllerProvider.overrideWith(() => pharmacy),
          notificationsControllerProvider.overrideWith(() => notifications),
          homeSignalsControllerProvider.overrideWith(() => homeSignals),
          familyControllerProvider.overrideWith(() => family),
          memoryControllerProvider.overrideWith(() => memory),
        ],
      );
    });
    tearDown(() => container.dispose());

    test('refreshes the pharmacy when it is on screen', () async {
      container.read(pharmacyControllerProvider);
      await container.read(refresher)('zad_pharmacy_items');
      expect(pharmacy.refreshes, 1);
    });

    test(
      'what the brain writes in the background reaches the open screens',
      () async {
        container
          ..read(pharmacyControllerProvider)
          ..read(notificationsControllerProvider);
        await container.read(refresher)('zad_pharmacy_doses');
        await container.read(refresher)('app_notifications');
        expect(pharmacy.refreshes, 1, reason: 'a dose marked by the brain');
        expect(notifications.refreshes, 1, reason: 'the notification centre');
      },
    );

    test('builds nothing that was not open', () async {
      await container.read(refresher)('zad_pharmacy_items');
      await container.read(refresher)('zad_transactions');
      expect(pharmacy.refreshes, 0);
      expect(container.exists(pharmacyControllerProvider), isFalse);
      expect(container.exists(budgetControllerProvider), isFalse);
    });

    test('an unknown table does nothing', () async {
      container.read(pharmacyControllerProvider);
      await container.read(refresher)('agent_logs');
      expect(pharmacy.refreshes, 0);
    });

    test('bumps pharmacySyncVersionProvider only when it is watched', () async {
      await container.read(refresher)('zad_pharmacy_items');
      expect(container.exists(pharmacySyncVersionProvider), isFalse);

      expect(container.read(pharmacySyncVersionProvider), 0);
      await container.read(refresher)('zad_pharmacy_items');
      expect(container.read(pharmacySyncVersionProvider), 1);
      await container.read(refresher)('zad_pharmacy_doses');
      expect(container.read(pharmacySyncVersionProvider), 2);
    });

    test(
      'covers home state, appointments, household, shares and memory',
      () async {
      expect(
        kLiveTables.keys,
        containsAll(<String>[
          'zad_home_state',
          'zad_appointments',
          'zad_household_members',
          'zad_family_shares',
          'zad_memory',
        ]),
      );
      expect(kHouseholdTables, contains('family_members'));

      container
        ..read(homeSignalsControllerProvider)
        ..read(familyControllerProvider)
        ..read(memoryControllerProvider);
      expect(container.read(pharmacySyncVersionProvider), 0);

      await container.read(refresher)('zad_home_state');
      await container.read(refresher)('zad_household_members');
      await container.read(refresher)('zad_family_shares');
      await container.read(refresher)('family_members');
      await container.read(refresher)('zad_memory');

      expect(homeSignals.refreshes, 2);
      expect(family.refreshes, 3);
      expect(memory.refreshes, 1);
      expect(container.read(pharmacySyncVersionProvider), 2);
    });
  });
}
