// A notification built while the app is closed speaks the saved app language:
// the background isolate has no providers, only the device box's file.

import 'dart:io';
import 'dart:ui' show Locale;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/l10n/device_strings.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/alerts/data/push_platform.dart';
import 'package:zad/shared/alerts/domain/push_alert.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Directory dir;
  final calls = <MethodCall>[];

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zad_lang');
    Hive.init(dir.path);
    messenger
      ..setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (_) async => dir.path,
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
    await Hive.close();
    await dir.delete(recursive: true);
  });

  test('nothing saved: Arabic', () async {
    expect((await loadDeviceStrings()).localeName, 'ar');
  });

  for (final tag in <String>['ar', 'en', 'tr']) {
    test('channels and buttons in $tag', () async {
      final device = await Hive.openBox<String>(ZadBoxes.device);
      await saveDeviceLocale(device, Locale(tag));
      final l = await ZadL10n.delegate.load(Locale(tag));

      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      await showAlertInBackground(
        const PushAlert(title: 't', body: 'b', proposalId: 'p'),
      );
      debugDefaultTargetPlatformOverride = null;

      final channels = <Object?, Object?>{
        for (final c in calls)
          if (c.method == 'createNotificationChannel')
            (c.arguments as Map)['id']: (c.arguments as Map)['name'],
      };
      expect(channels[kAlertChannelId], l.pushChannelName);
      expect(channels[kQuietChannelId], l.pushQuietChannelName);
      expect(channels[kFamilyChatChannelId], l.pushFamilyChatChannelName);
      expect(channels[kSosAlarmChannelId], l.pushSosChannelName);
      final shown = calls.singleWhere((c) => c.method == 'show');
      final android = (shown.arguments as Map)['platformSpecifics'] as Map;
      expect(
        <Object?>[
          for (final a in android['actions'] as List) (a as Map)['title'],
        ],
        <String>[l.pushYesMe, l.pushNotMe],
      );
      // The box the app holds open is untouched.
      expect(device.isOpen, isTrue);
    });
  }
}
