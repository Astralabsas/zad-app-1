// The alarm asked for while the app is closed: Zad's own ring, and its cancel.

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/alerts/data/native_alarm.dart';
import 'package:zad/shared/alerts/data/push_platform.dart';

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
}
