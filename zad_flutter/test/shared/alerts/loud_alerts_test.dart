// What must be heard with the app closed, as the background isolate draws it.

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/alerts/data/push_platform.dart';
import 'package:zad/shared/alerts/domain/push_alert.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('loud');
    messenger
      ..setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (call) async => dir.path,
      )
      ..setMockMethodCallHandler(
        const MethodChannel('dexterous.com/flutter/local_notifications'),
        (call) async {
          calls.add(call);
          return call.method == 'initialize' ? true : null;
        },
      );
    calls.clear();
  });

  tearDown(() async {
    debugDefaultTargetPlatformOverride = null;
    await dir.delete(recursive: true);
  });

  Future<Map<Object?, Object?>> draw(Map<String, dynamic> data) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    await showAlertInBackground(PushAlert.fromMessage(data: data));
    debugDefaultTargetPlatformOverride = null;
    final shown = calls.singleWhere((c) => c.method == 'show');
    return (shown.arguments as Map)['platformSpecifics'] as Map;
  }

  test('the emergency call rings as an alarm until answered', () async {
    final android = await draw(<String, dynamic>{
      'title': 't',
      'body': 'b',
      'channel': 'zad_sos',
    });
    expect(android['channelId'], kSosAlarmChannelId);
    expect(android['audioAttributesUsage'], AudioAttributesUsage.alarm.value);
    expect(android['additionalFlags'], <int>[4]);
    expect(android['timeoutAfter'], 120000);
    // The server names this one when the app is closed.
    expect(
      calls
          .where((c) => c.method == 'createNotificationChannel')
          .map((c) => (c.arguments as Map)['id']),
      containsAll(<String>[kSosChannelId, kSosAlarmChannelId]),
    );
  });

  test('a place reminder rings once on the alarm stream', () async {
    final android = await draw(<String, dynamic>{
      'title': 't',
      'body': 'b',
      'moment': 'place_reminder',
    });
    expect(android['channelId'], kPlaceChannelId);
    expect(android['audioAttributesUsage'], AudioAttributesUsage.alarm.value);
    expect(android['additionalFlags'], isNull);
  });

  test('a chat message stays an ordinary notification', () async {
    final android = await draw(<String, dynamic>{
      'title': 't',
      'body': 'b',
      'channel': 'zad_family_chat',
    });
    expect(android['additionalFlags'], isNull);
    expect(
      android['audioAttributesUsage'],
      AudioAttributesUsage.notification.value,
    );
  });
}
