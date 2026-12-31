/// Kotlin's `AlertPrefs` (`ProfileSubScreens.kt`): the assistant-alert
/// switches, on this device, under Kotlin's keys.
///
/// Every switch defaults to off — Kotlin's own fix for "a random voice in the
/// background": sound is the customer's choice, not a default.
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/l10n.dart';

/// The switches.
class AlertPrefs {
  /// Creates the store over the device box.
  const new(this._box);

  final Box<String> _box;

  /// «تنبيهات نقص المخزون».
  static const String lowInventory = 'alert_low_inventory';

  /// «تنبيهات تخطي الميزانية».
  static const String budgetOverrun = 'alert_budget_overrun';

  /// «تذكير التسبيح».
  static const String tasbihReminder = 'alert_tasbih_reminder';

  /// «رفيق زاد يناديني لو غبت» — on unless turned off.
  static const String companionNap = 'alert_companion_nap';

  /// «رفيق زاد يفكّرني بأكله ومَيّته» — on unless turned off.
  static const String companionCare = 'alert_companion_care';

  /// «النطق الصوتي للإشعارات والجرعات».
  static const String voiceSpokenAlerts = 'alert_voice_spoken_alerts';

  /// The spoken dose says the medicine's name too — off until turned on:
  /// whoever is near the phone hears it.
  static const String sayMedicineName = 'alert_say_medicine_name';

  /// «زاد يتعلّم مواعيد نومي من قفل الشاشة» (slice 37) — off until the
  /// customer turns it on after the disclosure (owner, 2026-12-03).
  static const String learnSleep = 'alert_learn_sleep';

  /// «"يا زاد" — الاستماع المستمر».
  static const String wakeWord = 'wake_word_enabled';

  /// «منبّه زاد يرن بنفسه» — on unless turned off.
  static const String zadRing = 'alert_zad_ring';

  static const String _toneMode = 'alert_voice_tone_mode';
  static const String _soundUri = 'notification_sound_uri';
  static const String _soundVersion = 'notification_sound_version';

  /// Device-box sub-key for the picked alarm sound URI.
  static const String soundUriKey = _soundUri;

  /// Device-box sub-key for the alarm sound version counter.
  static const String soundVersionKey = _soundVersion;

  /// The device-box key under which [key] is stored.
  static String boxKey(String key) => 'zad_alert_prefs:$key';

  static String _k(String key) => boxKey(key);

  /// Whether [key] is on. Off unless the customer turned it on.
  bool isEnabled(String key) => _box.get(_k(key)) == 'true';

  /// Whether [key] is on, with Kotlin's generator default: never set counts
  /// as on (`ZadViewModel` reads `alert_low_inventory` with `true`).
  bool isEnabledUnlessOff(String key) => _box.get(_k(key)) != 'false';

  /// Turns [key] on or off.
  void setEnabled(String key, {required bool enabled}) =>
      unawaited(_box.put(_k(key), '$enabled'));

  /// `gentle`, `professional` or `silent`.
  String get voiceToneMode => _box.get(_k(_toneMode)) ?? 'gentle';

  set voiceToneMode(String mode) => unawaited(_box.put(_k(_toneMode), mode));

  /// The picked alarm sound, or null for Zad's own tone.
  String? get notificationSoundUri => _box.get(_k(_soundUri));

  /// Picks a sound. The version moves every time, because an Android channel's
  /// sound cannot change after it is created — a new channel id carries it.
  void setNotificationSoundUri(String? uri) =>
      unawaited(saveNotificationSoundUri(uri));

  /// Saves a sound and flushes it to disk before scheduling or background
  /// reads.
  Future<void> saveNotificationSoundUri(String? uri, {int? minVersion}) async {
    final next = notificationSoundVersion + 1;
    final version = minVersion != null && minVersion > next ? minVersion : next;
    // Both writes start before the first await: a reader right after this call
    // must not see the new tone with the old version.
    await Future.wait<void>(<Future<void>>[
      if (uri == null)
        _box.delete(_k(_soundUri))
      else
        _box.put(_k(_soundUri), uri),
      _box.put(_k(_soundVersion), '$version'),
    ]);
  }

  /// How many times the sound changed.
  int get notificationSoundVersion =>
      int.tryParse(_box.get(_k(_soundVersion)) ?? '') ?? 0;
}

/// The languages Zad's recorded clips exist in (`res/raw`).
const List<String> kClipLanguages = <String>['eg', 'sa', 'en', 'tr'];

/// Zad's own alarm tone's channel.
const String kZadToneChannelId = 'zad_alarm_tone';

/// The channel of a dose that rings with Zad's recorded [voice].
String medicineAlarmChannelId(String voice) => 'zad_alarm_medicine_$voice';

/// Builds the alarm notification channel for [uri] and [version] (shared
/// between foreground scheduling and the closed-app push isolate).
AndroidNotificationChannel alarmChannelFor({
  required String? uri,
  required int version,
  required ZadL10n l10n,
  String? voice,
}) {
  final id = uri != null
      ? 'zad_alarm_v$version'
      : voice != null
      ? medicineAlarmChannelId(voice)
      : kZadToneChannelId;
  return AndroidNotificationChannel(
    id,
    l10n.alarmChannelName,
    importance: Importance.max,
    sound: uri != null
        ? UriAndroidNotificationSound(uri)
        : RawResourceAndroidNotificationSound(voice != null ? id : 'zad_alarm'),
    audioAttributesUsage: AudioAttributesUsage.alarm,
  );
}

/// The channel of what must be heard at its time (doses, suhoor), on the alarm
/// stream, so a phone on silent still rings. A picked tone, or else Zad's own:
/// the plain ring, or with [voice] the ring that says the medicine is due. A
/// channel's sound is fixed once created, so each sound has its own id.
AndroidNotificationChannel alarmChannel(
  AlertPrefs prefs,
  ZadL10n l10n, {
  String? voice,
}) => alarmChannelFor(
  uri: prefs.notificationSoundUri,
  version: prefs.notificationSoundVersion,
  l10n: l10n,
  voice: voice,
);

/// What Zad says by itself with the app closed, besides the doses.
const List<String> kVoiceMoments = <String>[
  'prayer',
  'shortage',
  'appointment',
];

/// A spoken moment's channel, and its `res/raw` clip.
String voiceChannelId(String moment, String voice) =>
    'zad_voice_${moment}_$voice';

/// [moment]'s channel: the chime and Zad's words, on the notification stream.
AndroidNotificationChannel voiceChannel(
  String moment,
  String voice,
  ZadL10n l10n,
) {
  final id = voiceChannelId(moment, voice);
  return AndroidNotificationChannel(
    id,
    switch (moment) {
      'prayer' => l10n.voiceChannelPrayer,
      'shortage' => l10n.voiceChannelShortage,
      _ => l10n.voiceChannelAppointment,
    },
    importance: Importance.high,
    sound: RawResourceAndroidNotificationSound(id),
  );
}

/// The switches.
final alertPrefsProvider = Provider<AlertPrefs>(
  (ref) => AlertPrefs(ref.watch(localStoreProvider).device),
);

const MethodChannel _ringtone = MethodChannel('zad/ringtone');

/// The system alarm-sound picker. Returns `(cancelled, unavailable, uri)`.
Future<({bool cancelled, bool unavailable, String? uri})>
pickNotificationSound({required String title, String? existing}) async {
  try {
    final r = await _ringtone.invokeMapMethod<String, Object?>(
      'pick',
      <String, Object?>{'title': title, 'existing': existing},
    );
    return (
      cancelled: r?['cancelled'] == true,
      unavailable: r?['unavailable'] == true,
      uri: r?['uri'] as String?,
    );
  } on Object {
    return (cancelled: true, unavailable: true, uri: null);
  }
}

/// Reads and clears a pick saved when Android recreated the activity while the
/// ringtone picker was open.
Future<({bool hasResult, String? uri})> takePendingNotificationSound() async {
  try {
    final r = await _ringtone.invokeMapMethod<String, Object?>('takePending');
    if (r == null) return (hasResult: false, uri: null);
    return (hasResult: true, uri: r['uri'] as String?);
  } on Object {
    return (hasResult: false, uri: null);
  }
}

/// The alarm stream's volume, or null when the phone does not say.
Future<int?> alarmVolume() async {
  try {
    return await _ringtone.invokeMethod<int>('alarmVolume');
  } on Object {
    return null;
  }
}

/// The display title of [uri], or of the default sound.
Future<String?> notificationSoundTitle(String? uri) async {
  try {
    return await _ringtone.invokeMethod<String>('title', <String, Object?>{
      'uri': uri,
    });
  } on Object {
    return null;
  }
}
