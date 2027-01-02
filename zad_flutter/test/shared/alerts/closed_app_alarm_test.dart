// The alarm asked for while the app is closed: Zad's own ring, and its cancel.

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/alerts/application/local_reminders.dart';
import 'package:zad/shared/alerts/data/alert_prefs.dart';
import 'package:zad/shared/alerts/data/native_alarm.dart';
import 'package:zad/shared/alerts/data/push_platform.dart';
import 'package:zad/shared/alerts/domain/push_alert.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/pharmacy/domain/medicine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('ring');
    messenger
      ..setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (call) async => dir.path,
      )
      ..setMockMethodCallHandler(
        const MethodChannel('dexterous.com/flutter/local_notifications'),
        (call) async {
          calls.add(call);
          return switch (call.method) {
            'initialize' ||
            'areNotificationsEnabled' ||
            'canScheduleExactNotifications' => true,
            _ => null,
          };
        },
      );
    calls.clear();
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    AndroidFlutterLocalNotificationsPlugin.registerWith();
  });

  tearDown(() async {
    debugDefaultTargetPlatformOverride = null;
    await Hive.close();
    await dir.delete(recursive: true);
  });

  const request = AlarmRequest(hour: 6, minute: 30, label: 'x');

  Iterable<Map<Object?, Object?>> of(String method) => calls
      .where((c) => c.method == method)
      .map((c) => c.arguments as Map<Object?, Object?>);

  test('schedules the ring under the id its cancel uses', () async {
    await showAlarmNotice(request, ring: true);
    final ring = of('zonedSchedule').single;
    expect(ring['id'], ringIdsOf(request).single);
    expect(ring['payload'], request.toPayload());
    final android = ring['platformSpecifics']! as Map;
    expect(android['audioAttributesUsage'], AudioAttributesUsage.alarm.value);
    expect(
      (android['actions'] as List).single,
      containsPair('id', kAlarmCancelActionId),
    );
    // The notice that a tap puts it in the phone's clock.
    expect(of('show').single['payload'], request.toPayload());
  });

  test('a suggestion rings nothing until it is tapped', () async {
    await showAlarmNotice(request);
    expect(of('zonedSchedule'), isEmpty);
    expect(of('show'), hasLength(1));
  });

  test('the cancel action cancels the ring and does not set the clock', () {
    List<int>? cancelled;
    var set = 0;
    routeNotificationResponse(
      actionId: kAlarmCancelActionId,
      payload: request.toPayload(),
      onOpened: (_) => fail('opened'),
      onAlarm: (_) => set++,
      onCancelRing: (ids) => cancelled = ids,
    );
    expect(cancelled, ringIdsOf(request));
    expect(set, 0);
  });

  test(
    'switch off skips zonedSchedule and shows tap wording for alarm and timer',
    () async {
      Hive.init(dir.path);
      final box = await Hive.openBox<String>(ZadBoxes.device);
      await box.put(AlertPrefs.boxKey(AlertPrefs.zadRing), 'false');
      await box.close();

      await showAlarmNotice(request, ring: true);
      expect(of('zonedSchedule'), isEmpty);
      final shown = of('show').single;
      expect(shown['body'], request.noticeText(zadL10nArabic));
      expect(shown['body'], isNot(request.ringText(zadL10nArabic)));

      calls.clear();
      const timer = NativeTimerRequest(durationSeconds: 300, label: 'tea');
      await showTimerNotice(timer, ring: true);
      expect(of('zonedSchedule'), isEmpty);
      final shownTimer = of('show').single;
      expect(shownTimer['body'], timer.noticeText(zadL10nArabic));
    },
  );

  test('unreadable snapshot defaults to ringing (ON)', () async {
    await File('${dir.path}/${ZadBoxes.device}.hive')
        .writeAsBytes(<int>[1, 2, 3, 4]);
    await showAlarmNotice(request, ring: true);
    expect(of('zonedSchedule'), hasLength(1));
    expect(of('show').single['body'], request.ringText(zadL10nArabic));
  });

  test('a running countdown keeps its ring time in the payload', () async {
    const timer = NativeTimerRequest(durationSeconds: 300, label: 'tea');
    final before = DateTime.now();
    await showTimerNotice(timer, ring: true);
    final scheduled = of('zonedSchedule').single;
    final payload = scheduled['payload']! as String;

    final ring = timerRingFromPayload(payload, now: before)!;
    expect(ring.id, scheduled['id']);
    expect(ring.at.difference(before).inSeconds, inInclusiveRange(299, 302));
    // Due already, or set by an older version: nothing to move.
    expect(
      timerRingFromPayload(
        payload,
        now: before.add(const Duration(minutes: 6)),
      ),
      isNull,
    );
    expect(timerRingFromPayload(timer.toPayload(), now: before), isNull);
  });

  test('isZadRingId matches only alarm and timer ring ranges', () {
    const alarm = AlarmRequest(
      hour: 23,
      minute: 59,
      label: 'a',
      days: <int>[1, 7],
    );
    for (final id in ringIdsOf(alarm)) {
      expect(isZadRingId(id), isTrue);
    }
    expect(
      isZadRingId(timerRingId(const NativeTimerRequest(durationSeconds: 60))),
      isTrue,
    );
    expect(
      isZadRingId(
        timerRingId(
          const NativeTimerRequest(durationSeconds: kMaxNativeTimerSeconds),
        ),
      ),
      isTrue,
    );
    // Doses / prayer (0x1xxxxxxx), tasbih / pet / alarm test (0x7Axxxxxx),
    // sharing notice (7301), and out-of-range ids must not match.
    for (final other in <int>[
      0,
      7301,
      0x10000001,
      0x1FFFFFFF,
      0x7A000001,
      0x7A000002,
      0x7A000030,
      0x7AFFFFFF,
      0x7D000000,
    ]) {
      expect(
        isZadRingId(other),
        isFalse,
        reason: 'id 0x${other.toRadixString(16)}',
      );
    }
  });

  test('switch off leaves doses, suhoor and emergency calls ringing', () async {
    tz_data.initializeTimeZones();
    Hive.init(dir.path);
    final store = await ZadLocalStore.open();
    AlertPrefs(store.device).setEnabled(AlertPrefs.zadRing, enabled: false);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    final container = ProviderContainer(
      overrides: [
        localStoreProvider.overrideWithValue(store),
        accountTimeZoneProvider.overrideWithValue('Africa/Cairo'),
        accountCountryProvider.overrideWithValue('EG'),
      ],
    );
    addTearDown(container.dispose);

    // Medicine dose still schedules on the alarm channel.
    const med = Medicine(
      id: 'med-1',
      userId: 'u1',
      name: 'VitD',
      doseTimesRaw: '09:00',
      remainingQuantity: 10,
    );
    await container.read(localRemindersProvider).syncDoses(<Medicine>[med]);
    expect(of('zonedSchedule'), hasLength(1));
    final doseDetails = of('zonedSchedule').single['platformSpecifics']! as Map;
    expect(
      doseDetails['audioAttributesUsage'],
      AudioAttributesUsage.alarm.value,
    );

    // Suhoor uses alarmChannel on the alarm stream regardless of zadRing.
    final suhoorChannel = alarmChannel(AlertPrefs(store.device), zadL10nArabic);
    expect(suhoorChannel.audioAttributesUsage, AudioAttributesUsage.alarm);

    // Emergency call still shows on the SOS alarm channel.
    calls.clear();
    await showAlertInBackground(
      const PushAlert(title: 'SOS', body: 'help', channelId: kSosChannelId),
    );
    final sos = of('show').single['platformSpecifics']! as Map;
    expect(sos['channelId'], kSosAlarmChannelId);
    expect(sos['audioAttributesUsage'], AudioAttributesUsage.alarm.value);
  });

  test(
    'tone change re-schedules pending Zad alarm rings on the new channel',
    () async {
      tz_data.initializeTimeZones();
      Hive.init(dir.path);
      final store = await ZadLocalStore.open();
      final prefs = AlertPrefs(store.device);
      const repeating = AlarmRequest(
        hour: 7,
        minute: 15,
        label: 'Work',
        days: <int>[2],
        zone: 'Africa/Cairo',
      );
      const countdown = NativeTimerRequest(durationSeconds: 300);
      final pendingRing = alarmRings(repeating, now: DateTime.now()).single;
      messenger.setMockMethodCallHandler(
        const MethodChannel('dexterous.com/flutter/local_notifications'),
        (call) async {
          calls.add(call);
          return switch (call.method) {
            'initialize' ||
            'areNotificationsEnabled' ||
            'canScheduleExactNotifications' => true,
            'pendingNotificationRequests' => <Map<String, Object?>>[
              <String, Object?>{
                'id': pendingRing.id,
                'title': 'Work',
                'body': 'المنبّه',
                'payload': repeating.toPayload(),
              },
              <String, Object?>{
                'id': timerRingId(countdown),
                'title': 'Tea',
                'body': 'المنبّه',
                'payload': countdown.toPayload(
                  ringsAt: DateTime.now().add(const Duration(minutes: 4)),
                ),
              },
              <String, Object?>{
                'id': 0x10000042,
                'title': 'Dose',
                'body': 'Med',
                'payload': 'dose:1',
              },
            ],
            _ => null,
          };
        },
      );

      prefs.setNotificationSoundUri('content://media/alarm/9');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final container = ProviderContainer(
        overrides: [localStoreProvider.overrideWithValue(store)],
      );
      addTearDown(container.dispose);

      await container.read(localRemindersProvider).syncZadRings();
      final scheduled = of('zonedSchedule').toList();
      expect(scheduled.map((c) => c['id']), <int>[
        pendingRing.id,
        timerRingId(countdown),
      ]);
      for (final c in scheduled) {
        expect((c['platformSpecifics']! as Map)['channelId'], 'zad_alarm_v1');
      }
      final entry = scheduled.first;
      expect(entry['id'], pendingRing.id);
      expect(entry['payload'], repeating.toPayload());
      expect(
        entry['matchDateTimeComponents'],
        DateTimeComponents.dayOfWeekAndTime.index,
      );
      final android = entry['platformSpecifics']! as Map;
      expect(android['channelId'], 'zad_alarm_v1');
    },
  );

  test(
    'closed-app ring reads saved tone snapshot, creates channel, and uses URI',
    () async {
      tz_data.initializeTimeZones();
      Hive.init(dir.path);
      final box = await Hive.openBox<String>(ZadBoxes.device);
      await box.put(
        AlertPrefs.boxKey(AlertPrefs.soundUriKey),
        'content://media/alarm/42',
      );
      await box.put(AlertPrefs.boxKey(AlertPrefs.soundVersionKey), '3');
      await box.close();

      await showAlarmNotice(request, ring: true);
      final created = of('createNotificationChannel').toList();
      expect(
        created.any(
          (c) =>
              c['id'] == 'zad_alarm_v3' &&
              c['sound'] == 'content://media/alarm/42' &&
              c['soundSource'] == 1,
        ),
        isTrue,
      );
      final android = of('zonedSchedule').single['platformSpecifics']! as Map;
      expect(android['channelId'], 'zad_alarm_v3');
      expect(android['sound'], 'content://media/alarm/42');
      expect(android['soundSource'], 1); // a uri, not a file of the app
    },
  );
}
