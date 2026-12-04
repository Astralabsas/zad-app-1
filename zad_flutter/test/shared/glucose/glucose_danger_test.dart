// The offline danger alert: raised on the phone from the patient's own
// limits with no network, with the doctor's words exactly as written.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/local/screen_cache.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/data/sync/outbox.dart';
import 'package:zad/core/l10n/app_language.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/glucose/presentation/glucose_danger_screen.dart';
import 'package:zad/shared/glucose/application/glucose_controller.dart';
import 'package:zad/shared/glucose/application/glucose_notifier.dart';
import 'package:zad/shared/glucose/data/glucose_repository.dart';
import 'package:zad/shared/glucose/domain/glucose.dart';

/// No network at all.
class _OfflineRemote implements GlucoseRemote {
  @override
  Future<Map<String, dynamic>> overview(String? owner) =>
      throw const SocketException('offline');
  @override
  Future<Map<String, dynamic>> people() =>
      throw const SocketException('offline');
  @override
  Future<List<Map<String, dynamic>>> openAlerts() =>
      throw const SocketException('offline');
  @override
  Future<void> ackAlert(String alertId) =>
      throw const SocketException('offline');
  @override
  Future<void> commit(
    String kind,
    String eventId,
    Map<String, dynamic> payload,
    DateTime occurredAt,
  ) => throw const SocketException('offline');
}

class _Notifier extends GlucoseNotifier {
  new();
  final List<String> bodies = <String>[];

  final List<DateTime?> checks = <DateTime?>[];

  @override
  Future<void> mealCheck(DateTime? at, DateTime now, ZadL10n l) async =>
      checks.add(at);

  @override
  Future<void> danger(
    GlucoseReading reading,
    GlucoseSettings settings,
    ZadL10n l,
  ) async => bodies.add(dangerAlertText(reading, settings, l).body);
}

const String _doctor =
    'لو أقل من ٧٠: ١٥ جرام عصير\n  وقيس بعد ربع ساعة — د. سامي';

void main() {
  late Directory dir;

  setUpAll(() async {
    dir = await Directory.systemTemp.createTemp('glucose');
    Hive.init(dir.path);
  });

  tearDownAll(() async {
    await Hive.close();
    await dir.delete(recursive: true);
  });

  test(
    'offline, a reading past the limit alerts and is kept to send',
    () async {
      final documents = await Hive.openBox<String>(ZadBoxes.documents);
      final outbox = await Hive.openBox<String>(ZadBoxes.outbox);
      await ScreenCache(documents)
          .write('glucose', 'u1', <Map<String, dynamic>>[
            <String, dynamic>{
              'settings': <String, dynamic>{
                'enabled': true,
                'unit': 'mg_dl',
                'low_limit': 70,
                'high_limit': 250,
                'doctor_instructions': _doctor,
              },
            },
          ]);
      final notifier = _Notifier();
      final container = ProviderContainer(
        overrides: [
          glucoseRemoteProvider.overrideWithValue(_OfflineRemote()),
          glucoseNotifierProvider.overrideWithValue(notifier),
          signedInUserIdProvider.overrideWithValue(() => 'u1'),
          screenCacheProvider.overrideWithValue(ScreenCache(documents)),
          outboxProvider.overrideWithValue(
            Outbox(
              box: outbox,
              send: (_) => throw const SocketException('offline'),
            ),
          ),
          zadL10nProvider.overrideWithValue(zadL10nArabic),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(glucoseControllerProvider.notifier);
      final normal = await controller.addReading(
        value: 120,
        at: DateTime.now(),
      );
      expect(normal.danger, isNull);
      expect(notifier.bodies, isEmpty);

      final low = await controller.addReading(value: 55, at: DateTime.now());
      expect(low.danger, GlucoseDanger.low);
      expect(notifier.bodies.single, contains(_doctor));
      expect(container.read(outboxProvider).entries(), hasLength(2));
      expect(
        container.read(glucoseControllerProvider).data.readings,
        hasLength(2),
      );
    },
  );

  testWidgets('the danger screen shows the number and the words verbatim', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: GlucoseDangerScreen(
          reading: GlucoseReading(
            id: 'r',
            value: 55,
            unit: GlucoseUnit.mgDl,
            at: DateTime(2026, 12, 4),
          ),
          danger: GlucoseDanger.low,
          settings: const GlucoseSettings(
            doctorInstructions: _doctor,
            doctorPhone: '0100',
          ),
        ),
      ),
    );
    expect(find.text('55 mg/dL'), findsOneWidget);
    expect(find.text(_doctor), findsOneWidget);
    expect(find.text(zadL10nArabic.glCallDoctor), findsOneWidget);
    expect(find.text(zadL10nArabic.glMeasureAgain), findsOneWidget);
  });
}
