// The alarm reminders (doses, suhoor) do not wait on the network reads, and
// are scheduled again once exact alarms are asked for.

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/alerts/application/local_reminders.dart';
import 'package:zad/shared/documents/domain/important_document.dart';
import 'package:zad/shared/pharmacy/data/pharmacy_repository.dart';
import 'package:zad/shared/pharmacy/domain/medicine.dart';

class _Offline extends LocalReminders {
  new(super._ref, this.ran);

  final List<String> ran;

  @override
  Future<void> syncDoses(List<Medicine> medicines) async => ran.add('doses');

  @override
  Future<void> syncPrayer() async => ran.add('prayer');

  @override
  Future<void> syncTasbih({bool doneToday = false}) async {}

  @override
  Future<void> syncSeasons() async => throw Exception('offline');

  @override
  Future<void> syncDocuments([List<ImportantDocument>? documents]) async {}
}

class _PrayerFails extends LocalReminders {
  new(super._ref, this.ran);

  final List<String> ran;

  @override
  Future<void> syncDoses(List<Medicine> medicines) async => ran.add('doses');

  @override
  Future<void> syncZadRings() async => ran.add('zadRings');

  @override
  Future<void> syncPrayer() async => throw Exception('offline');

  @override
  Future<void> syncTasbih({bool doneToday = false}) async {}

  @override
  Future<void> syncSeasons() async {}

  @override
  Future<void> syncDocuments([List<ImportantDocument>? documents]) async {}
}

class _NoMedicines extends Fake implements PharmacyRepository {
  @override
  List<Medicine> cached() => const <Medicine>[];
}

void main() {
  late List<String> ran;
  late LocalReminders reminders;

  setUp(() {
    // The plugin is registered but, off Android, resolves to nothing.
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    ran = <String>[];
    final provider = Provider<LocalReminders>((ref) => _Offline(ref, ran));
    final container = ProviderContainer(
      overrides: [pharmacyRepositoryProvider.overrideWithValue(_NoMedicines())],
    );
    addTearDown(container.dispose);
    reminders = container.read(provider);
  });

  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('a failed network read does not skip doses or suhoor', () async {
    await reminders.resyncAll();
    expect(ran, <String>['doses', 'prayer']);
  });

  test('asking for exact alarms schedules them again', () async {
    await reminders.requestExact();
    expect(ran, <String>['doses', 'prayer']);
  });

  test('a prayer failure does not skip pending Zad alarm rings', () async {
    final steps = <String>[];
    final provider = Provider<LocalReminders>(
      (ref) => _PrayerFails(ref, steps),
    );
    final container = ProviderContainer(
      overrides: [pharmacyRepositoryProvider.overrideWithValue(_NoMedicines())],
    );
    addTearDown(container.dispose);

    await container.read(provider).resyncAll();
    expect(steps, <String>['doses', 'zadRings']);
  });
}
