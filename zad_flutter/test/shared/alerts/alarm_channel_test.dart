// Doses and suhoor ring as an alarm: Zad's tone (or its voice) at the alarm
// volume, and a picked sound gets a new channel (Android never changes one it
// has made).

// Each switch is read back between two changes of the next one.
// ignore_for_file: cascade_invocations

import 'dart:io';
import 'dart:ui' show Locale;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/alerts/application/local_reminders.dart';
import 'package:zad/shared/alerts/data/alert_prefs.dart';
import 'package:zad/shared/alerts/data/native_alarm.dart';
import 'package:zad/shared/alerts/data/push_platform.dart';
import 'package:zad/shared/alerts/domain/push_alert.dart';

void main() {
  test('Zad tone first, then the picked one on a new channel', () async {
    final dir = await Directory.systemTemp.createTemp('zad_alarm');
    Hive.init(dir.path);
    addTearDown(() async {
      await Hive.close();
      await dir.delete(recursive: true);
    });
    final prefs = AlertPrefs(await Hive.openBox<String>('device'));

    final ar = await ZadL10n.delegate.load(const Locale('ar'));
    final first = alarmChannel(prefs, ar);
    expect(first.id, 'zad_alarm_tone');
    expect(first.sound?.sound, 'zad_alarm');
    final said = alarmChannel(prefs, ar, voice: 'eg');
    expect(said.id, 'zad_alarm_medicine_eg');
    expect(said.sound?.sound, 'zad_alarm_medicine_eg');
    expect(said.audioAttributesUsage, AudioAttributesUsage.alarm);
    expect(first.audioAttributesUsage, AudioAttributesUsage.alarm);
    expect(first.importance, Importance.max);

    prefs.setNotificationSoundUri('content://media/internal/audio/media/7');
    final picked = alarmChannel(prefs, ar);
    expect(picked.sound?.sound, 'content://media/internal/audio/media/7');
    expect(picked.id, isNot(first.id));
  });

  test(
    'a dose says itself only with the switch on, Zad tone, no name, awake',
    () async {
      final dir = await Directory.systemTemp.createTemp('zad_dose_sound');
      Hive.init(dir.path);
      addTearDown(() async {
        await Hive.close();
        await dir.delete(recursive: true);
      });
      final prefs = AlertPrefs(await Hive.openBox<String>('device'));
      String? at(int minute) => doseRingVoice(
        prefs,
        localeName: 'ar',
        country: 'EG',
        minute: minute,
        bed: 23 * 60,
        wake: 7 * 60,
      );

      expect(at(12 * 60), 'eg');
      expect(at(2 * 60), isNull, reason: 'asleep: the plain ring');
      prefs.setEnabled(AlertPrefs.voiceSpokenAlerts, enabled: false);
      expect(at(12 * 60), isNull);
      prefs.setEnabled(AlertPrefs.voiceSpokenAlerts, enabled: true);
      prefs.setEnabled(AlertPrefs.sayMedicineName, enabled: true);
      expect(at(12 * 60), isNull, reason: 'the phone voice says the name');
      prefs.setEnabled(AlertPrefs.sayMedicineName, enabled: false);
      prefs.setNotificationSoundUri('content://media/internal/audio/media/7');
      expect(at(12 * 60), isNull, reason: 'the picked tone');
    },
  );

  test('a closed app speaks on the channel the app made, else not at all', () {
    PushAlert push(String moment) => PushAlert.fromMessage(
      data: <String, dynamic>{'title': 't', 'moment': moment},
    );
    const made = <String>['zad_agent_channel', 'zad_voice_shortage_sa'];

    expect(voiceChannelFor(push('shortage'), made), 'zad_voice_shortage_sa');
    expect(voiceChannelFor(push('appointment_soon'), made), isNull);
    expect(voiceChannelFor(push('morning'), made), isNull);
  });

  test('a closed-app alarm rings in the account zone, or once without one', () {
    tz_data.initializeTimeZones();
    // Friday 25 December 2026, 10:00 UTC (12:00 in Cairo).
    final now = DateTime.utc(2026, 12, 25, 10);
    const daily = AlarmRequest(
      hour: 6,
      minute: 30,
      label: '',
      days: <int>[7, 1],
      zone: 'Africa/Cairo',
    );
    final rings = alarmRings(daily, now: now);
    expect(rings.map((r) => r.at.day), <int>[26, 27]);
    expect(rings.every((r) => r.weekly && r.at.hour == 6), isTrue);
    expect(ringIdsOf(daily), containsAll(rings.map((r) => r.id)));
    expect(
      alarmRings(daily, now: now).map((r) => r.id),
      rings.map((r) => r.id),
    );

    final once = alarmRings(
      const AlarmRequest(hour: 6, minute: 30, label: '', days: <int>[2]),
      now: now,
    );
    expect(once.single.weekly, isFalse);
    expect(once.single.at.isAfter(now), isTrue);
  });
}
