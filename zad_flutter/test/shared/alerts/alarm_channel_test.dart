// Doses and suhoor ring as an alarm: the alarm tone at the alarm volume, and
// a picked sound gets a new channel (Android never changes one it has made).

import 'dart:io';
import 'dart:ui' show Locale;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/alerts/data/alert_prefs.dart';

void main() {
  test('the phone tone first, then the picked one on a new channel', () async {
    final dir = await Directory.systemTemp.createTemp('zad_alarm');
    Hive.init(dir.path);
    addTearDown(() async {
      await Hive.close();
      await dir.delete(recursive: true);
    });
    final prefs = AlertPrefs(await Hive.openBox<String>('device'));

    final ar = await ZadL10n.delegate.load(const Locale('ar'));
    final first = alarmChannel(prefs, ar);
    expect(first.sound?.sound, 'content://settings/system/alarm_alert');
    expect(first.audioAttributesUsage, AudioAttributesUsage.alarm);
    expect(first.importance, Importance.max);

    prefs.setNotificationSoundUri('content://media/internal/audio/media/7');
    final picked = alarmChannel(prefs, ar);
    expect(picked.sound?.sound, 'content://media/internal/audio/media/7');
    expect(picked.id, isNot(first.id));
  });
}
