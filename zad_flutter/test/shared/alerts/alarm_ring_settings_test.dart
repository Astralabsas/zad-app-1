// AlarmRingSettings: switch saves & cancels only Zad rings, tone picker cancel
// changes nothing, tone row & test stay when off, PermissionsSheet has no
// duplicate exact-alarm row.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_kotlin_surfaces.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/home/presentation/essential_permissions.dart';
import 'package:zad/shared/alerts/application/local_reminders.dart';
import 'package:zad/shared/alerts/application/notification_access.dart';
import 'package:zad/shared/alerts/data/alert_prefs.dart';
import 'package:zad/shared/alerts/data/native_alarm.dart';
import 'package:zad/shared/alerts/presentation/alarm_ring_settings.dart';
import 'package:zad/shared/bank/application/bank_access_controller.dart';

class _BankOn extends BankAccessController {
  @override
  BankAccessState build() => const BankAccessState(granted: true, pending: 0);
}

class _TrackingReminders extends LocalReminders {
  new(super._ref, {this.onResync});

  final Future<void> Function()? onResync;
  int resyncCalls = 0;

  @override
  Future<void> resyncAll() async {
    resyncCalls++;
    await onResync?.call();
  }

  @override
  Future<bool> canScheduleExact() async => false;
}

/// The tone is written to disk before anything is said: real time, then frames.
Future<void> _saved(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

/// A tap whose handler writes to Hive runs in real time: a write begun in the
/// fake zone leaves the box lock stuck and teardown hangs.
Future<void> _tapAndSave(WidgetTester tester, Finder target) async {
  await tester.runAsync(() => tester.tap(target));
  await _saved(tester);
}

void main() {
  late Directory dir;
  late ZadLocalStore store;
  final cancelledIds = <int>[];
  var pendingList = <Map<String, Object?>>[];
  var pickResult = <String, Object?>{'cancelled': true, 'uri': null};

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zad_alarm_ring_settings');
    Hive.init(dir.path);
    store = await ZadLocalStore.open();
    cancelledIds.clear();
    pendingList = <Map<String, Object?>>[];
    pickResult = <String, Object?>{'cancelled': true, 'uri': null};
    AndroidFlutterLocalNotificationsPlugin.registerWith();

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      ..setMockMethodCallHandler(const MethodChannel('zad/ringtone'), (
        call,
      ) async {
        return switch (call.method) {
          'pick' => pickResult,
          'title' =>
            (call.arguments as Map?)?['uri'] == 'content://alarm/custom'
                ? 'Morning Chime'
                : null,
          'alarmVolume' => 5,
          _ => null,
        };
      })
      ..setMockMethodCallHandler(
        const MethodChannel('dexterous.com/flutter/local_notifications'),
        (call) async {
          if (call.method == 'pendingNotificationRequests') {
            return pendingList;
          }
          if (call.method == 'cancel') {
            final args = call.arguments;
            final id = args is int ? args : (args as Map)['id'] as int;
            cancelledIds.add(id);
            return null;
          }
          return switch (call.method) {
            'initialize' ||
            'areNotificationsEnabled' ||
            'canScheduleExactNotifications' => true,
            _ => null,
          };
        },
      );
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      ..setMockMethodCallHandler(const MethodChannel('zad/ringtone'), null)
      ..setMockMethodCallHandler(
        const MethodChannel('dexterous.com/flutter/local_notifications'),
        null,
      );
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  testWidgets(
    'toggle off saves pref, cancels only Zad rings, and keeps tone and test',
    (tester) async {
      final alarmId = ringIdsOf(
        const AlarmRequest(hour: 6, minute: 0, label: 'Wake'),
      ).single;
      final timerId = timerRingId(
        const NativeTimerRequest(durationSeconds: 90),
      );
      const doseId = 0x10000011;
      const tasbihId = 0x7A000001;
      const testId = 0x7A000030;
      Map<String, Object?> row(int id, String title) => <String, Object?>{
        'id': id,
        'title': title,
        'body': '',
        'payload': null,
      };
      pendingList = <Map<String, Object?>>[
        row(alarmId, 'Wake'),
        row(timerId, 'Tea'),
        row(doseId, 'Dose'),
        row(tasbihId, 'Tasbih'),
        row(testId, 'Test'),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [localStoreProvider.overrideWithValue(store)],
          child: const MaterialApp(
            locale: Locale('ar'),
            supportedLocales: ZadL10n.supportedLocales,
            localizationsDelegates: ZadL10n.localizationsDelegates,
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: SingleChildScrollView(child: AlarmRingSettings()),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final l = tester.element(find.byType(AlarmRingSettings)).l10n;
      expect(tester.widget<ZadSwitch>(find.byType(ZadSwitch)).value, isTrue);
      expect(find.text(l.psZadRingTitle), findsOneWidget);
      expect(find.text(l.psSoundZad), findsOneWidget);

      await tester.runAsync(() async {
        await tester.tap(find.byType(ZadSwitch));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();

      expect(tester.widget<ZadSwitch>(find.byType(ZadSwitch)).value, isFalse);
      expect(
        AlertPrefs(store.device).isEnabledUnlessOff(AlertPrefs.zadRing),
        isFalse,
      );
      expect(cancelledIds, unorderedEquals(<int>[alarmId, timerId]));
      // Tone row and test button stay visible because doses use the same tone.
      expect(find.text(l.psSoundTitle), findsOneWidget);
      expect(find.text(l.commonChange), findsOneWidget);
      expect(find.text(l.alarmTestCta), findsOneWidget);
    },
  );

  testWidgets('cancel in the tone picker changes nothing', (tester) async {
    late _TrackingReminders tracker;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localStoreProvider.overrideWithValue(store),
          localRemindersProvider.overrideWith(
            (ref) => tracker = _TrackingReminders(ref),
          ),
        ],
        child: const MaterialApp(
          locale: Locale('en'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          home: Scaffold(
            body: SingleChildScrollView(child: AlarmRingSettings()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final l = tester.element(find.byType(AlarmRingSettings)).l10n;
    pickResult = <String, Object?>{
      'cancelled': true,
      'uri': 'content://alarm/ignored',
    };
    await tester.tap(find.text(l.commonChange));
    await tester.pumpAndSettle();

    final prefs = AlertPrefs(store.device);
    expect(prefs.notificationSoundUri, isNull);
    expect(prefs.notificationSoundVersion, 0);
    expect(tracker.resyncCalls, 0);
    expect(find.text(l.psSoundZad), findsOneWidget);

    // Picking a real tone saves and resyncs; "Use Zad tone" resets it.
    pickResult = <String, Object?>{
      'cancelled': false,
      'uri': 'content://alarm/custom',
    };
    await tester.runAsync(() async {
      await tester.tap(find.text(l.commonChange));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();

    expect(prefs.notificationSoundUri, 'content://alarm/custom');
    expect(tracker.resyncCalls, 1);
    expect(find.text('Morning Chime'), findsOneWidget);
    expect(find.text(l.psSoundUseZad), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.text(l.psSoundUseZad));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();

    expect(prefs.notificationSoundUri, isNull);
    expect(tracker.resyncCalls, 2);
    expect(find.text(l.psSoundZad), findsOneWidget);
  });

  testWidgets(
    'PermissionsSheet avoids duplicate exact-alarm row in RTL large text',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localStoreProvider.overrideWithValue(store),
            bankAccessControllerProvider.overrideWith(_BankOn.new),
            batteryUnrestrictedProvider.overrideWithValue(() async => true),
            localRemindersProvider.overrideWith(_TrackingReminders.new),
          ],
          child: const MaterialApp(
            locale: Locale('ar'),
            supportedLocales: ZadL10n.supportedLocales,
            localizationsDelegates: ZadL10n.localizationsDelegates,
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(1.8)),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Scaffold(body: PermissionsSheet()),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final l = tester.element(find.byType(PermissionsSheet)).l10n;
      expect(find.text(l.permExactAlarmsTitle), findsOneWidget);
      expect(find.text(l.psZadRingTitle), findsOneWidget);
      expect(find.text(l.alarmTestCta), findsOneWidget);
      // The way out is in sight without scrolling, however long the list is.
      expect(find.text(l.permLater).hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'picker unavailable, silent pick, and refused tone show notices',
    (tester) async {
      late _TrackingReminders tracker;
      var refuseNext = false;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localStoreProvider.overrideWithValue(store),
            localRemindersProvider.overrideWith(
              (ref) => tracker = _TrackingReminders(
                ref,
                onResync: () async {
                  if (refuseNext) {
                    await AlertPrefs(store.device)
                        .saveNotificationSoundUri(null);
                  }
                },
              ),
            ),
          ],
          child: const MaterialApp(
            locale: Locale('en'),
            supportedLocales: ZadL10n.supportedLocales,
            localizationsDelegates: ZadL10n.localizationsDelegates,
            home: Scaffold(
              body: SingleChildScrollView(child: AlarmRingSettings()),
            ),
          ),
        ),
      );
      await _saved(tester);

      final l = tester.element(find.byType(AlarmRingSettings)).l10n;
      final prefs = AlertPrefs(store.device);

      // Picker unavailable (Case f).
      pickResult = <String, Object?>{'cancelled': true, 'unavailable': true};
      await _tapAndSave(tester, find.text(l.commonChange));
      expect(find.text(l.psSoundPickerUnavailable), findsOneWidget);
      expect(tracker.resyncCalls, 0);

      // Save a custom tone first, then simulate OEM silent/null pick (Case b).
      await tester.runAsync(
        () => prefs.saveNotificationSoundUri('content://alarm/custom'),
      );
      pickResult = <String, Object?>{'cancelled': false, 'uri': null};
      await _tapAndSave(tester, find.text(l.commonChange));
      expect(prefs.notificationSoundUri, 'content://alarm/custom');
      expect(find.text(l.psSoundSilentNotAllowed), findsOneWidget);
      expect(tracker.resyncCalls, 0);

      // Refused URI: resync clears pref, UI explains fallback to Zad tone.
      refuseNext = true;
      pickResult = <String, Object?>{
        'cancelled': false,
        'uri': 'content://alarm/bad',
      };
      await _tapAndSave(tester, find.text(l.commonChange));
      expect(prefs.notificationSoundUri, isNull);
      expect(find.text(l.psSoundRefused), findsOneWidget);
      expect(find.text(l.psSoundZad), findsOneWidget);
    },
  );

  testWidgets('restores pending pick after activity recreation', (
    tester,
  ) async {
    late _TrackingReminders tracker;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('zad/ringtone'), (
          call,
        ) async {
          return switch (call.method) {
            'takePending' => <String, Object?>{'uri': 'content://alarm/custom'},
            'title' =>
              (call.arguments as Map?)?['uri'] == 'content://alarm/custom'
                  ? 'Morning Chime'
                  : null,
            'alarmVolume' => 5,
            _ => null,
          };
        });
    await tester.runAsync(
      () => tester.pumpWidget(
        ProviderScope(
          overrides: [
            localStoreProvider.overrideWithValue(store),
            localRemindersProvider.overrideWith(
              (ref) => tracker = _TrackingReminders(ref),
            ),
          ],
          child: const MaterialApp(
            locale: Locale('en'),
            supportedLocales: ZadL10n.supportedLocales,
            localizationsDelegates: ZadL10n.localizationsDelegates,
            home: Scaffold(
              body: SingleChildScrollView(child: AlarmRingSettings()),
            ),
          ),
        ),
      ),
    );
    await _saved(tester);

    expect(
      AlertPrefs(store.device).notificationSoundUri,
      'content://alarm/custom',
    );
    expect(tracker.resyncCalls, 1);
    expect(find.text('Morning Chime'), findsOneWidget);
  });

  testWidgets('missing store shows plain message', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          locale: Locale('en'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          home: Scaffold(body: AlarmRingSettings()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final l = tester.element(find.byType(AlarmRingSettings)).l10n;
    expect(find.text(l.psSoundUnavailable), findsOneWidget);
  });

  testWidgets('blocked notifications show notice and enable action', (
    tester,
  ) async {
    var enabledCalls = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localStoreProvider.overrideWithValue(store),
          localRemindersProvider.overrideWith(_TrackingReminders.new),
          notificationStandProvider.overrideWithValue(
            NotificationStand.blocked,
          ),
          enableNotificationsProvider.overrideWithValue(() async {
            enabledCalls++;
          }),
        ],
        child: const MaterialApp(
          locale: Locale('en'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          home: Scaffold(
            body: SingleChildScrollView(child: AlarmRingSettings()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final l = tester.element(find.byType(AlarmRingSettings)).l10n;
    expect(find.text(l.psSoundNotifsOff), findsOneWidget);
    // The exact-alarm row below has its own «enable».
    await tester.tap(
      find.descendant(
        of: find.widgetWithText(ListTile, l.psSoundNotifsOff),
        matching: find.text(l.permEnable),
      ),
    );
    await tester.pumpAndSettle();
    expect(enabledCalls, 1);
  });
}
