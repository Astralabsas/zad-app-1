/// The reminders Kotlin raises on the phone itself, without the server:
///
/// - **Doses** (`PharmacyReminderScheduler`): one daily alarm per medicine
///   per dose time, exact when Android allows it and within a few minutes
///   when it does not — «موعد الدواء / حان موعد جرعة X». Stale ones (a
///   medicine removed, a time changed) are cancelled on every resync.
/// - **Tasbiha** (`TasbihaReminderWorker`): 17:00 daily, only on a day the
///   member has not said tasbih yet — «🌱 وقت التسبيح».
/// - **Seasons** (`SeasonalEventReminderWorker`): once per event per year,
///   at 09:00, from 30 days before it — «📅 X قريباً».
/// - **Documents** (ZAD_LIVING_BRAIN.md slice 32): at 10:00 on each stage day
///   still ahead of a passport, ID, residence or licence — «🪪 X بينتهي…».
///   No server and no push token needed; the brain hears the same stages
///   through its staff round.
///
/// All times are in the account's market zone, not the device's. The
/// morning summary is not here because Kotlin itself moved it to the server.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/app_language.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart' show lookupZadL10n;
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/alerts/data/alert_prefs.dart';
import 'package:zad/shared/alerts/data/native_alarm.dart';
import 'package:zad/shared/alerts/data/push_platform.dart';
import 'package:zad/shared/alerts/data/spoken_alerts.dart';
import 'package:zad/shared/alerts/domain/push_alert.dart';
import 'package:zad/shared/companion/application/companion_controller.dart';
import 'package:zad/shared/companion/application/fourth_wall.dart'
    show quietFromHour, quietUntilHour;
import 'package:zad/shared/companion/domain/pet_care.dart';
import 'package:zad/shared/documents/domain/important_document.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/nearby/domain/nearby.dart';
import 'package:zad/shared/pharmacy/data/pharmacy_repository.dart';
import 'package:zad/shared/pharmacy/domain/medicine.dart';
import 'package:zad/shared/prayer/data/prayer_store.dart';
import 'package:zad/shared/prayer/data/suhoor_repository.dart';
import 'package:zad/shared/prayer/domain/fasting.dart';
import 'package:zad/shared/prayer/domain/prayer_day.dart';
import 'package:zad/shared/prayer/domain/prayer_schedule.dart';
import 'package:zad/shared/settings/data/settings_repository.dart';

/// Doses before they rang as an alarm; removed from the phone's settings.
const String _oldDoseChannel = 'zad_pharmacy_reminders';
const String _tasbihChannel = 'zad_tasbih_reminder';
const String _seasonChannel = 'zad_seasonal_reminders';
const String _documentChannel = 'zad_document_reminders';

/// Only an explicit false (prayer mode "not now" or switched off) blocks the
/// on-device prayer reminders; null (not asked yet) keeps today's behaviour.
bool prayerRemindersAllowed({required bool? prayerMode}) => prayerMode != false;

const String _prayerChannel = 'zad_prayer_reminders';

const String _doseIdsKey = 'reminder_dose_ids';
const String _seasonKeyPrefix = 'reminder_season_';
const String _documentIdsKey = 'reminder_document_ids';
const int _tasbihId = 0x7A000001;
const String _companionChannel = 'zad_companion_nap';
const int _napFirstId = 0x7A000002;
const int _napSecondId = 0x7A000003;
const int _careId = 0x7A000004;
const int _privateId = 0x7A000005;
const String _privateChannel = 'zad_private_reminders';
const String _activationChannel = 'zad_activation_reminders';
const int _activationFirstId = 0x7A000020;

/// What home's activation card remembers; forgotten with the account.
const String _activationStateKey = 'activation_state';

/// When the suhoor reminder rings: the household's time on Fajr's morning when
/// it is before Fajr, else [PrayerSettings.suhoorLead] before it.
tz.TZDateTime suhoorRing(tz.TZDateTime fajr, int? household) {
  if (household != null) {
    final at = tz.TZDateTime(
      fajr.location,
      fajr.year,
      fajr.month,
      fajr.day,
      household ~/ 60,
      household % 60,
    );
    if (at.isBefore(fajr)) return at;
  }
  return fajr.subtract(PrayerSettings.suhoorLead);
}

/// The follow-ups after the first care call (`companionCareCalls`).
const List<int> _careFollowUpIds = <int>[
  0x7A000010,
  0x7A000011,
  0x7A000012,
  0x7A000013,
  0x7A000014,
  0x7A000015,
];

/// When رفيق زاد calls a customer who has been away: two days after the last
/// open, and again two days after that — once a day at most, and never at
/// night (a time before 09:00 or after 21:00 moves to 19:00). Every open
/// reschedules both, so they only ring for someone really away.
List<tz.TZDateTime> companionNapTimes(tz.TZDateTime lastOpen) =>
    <tz.TZDateTime>[
      _daytime(lastOpen.add(const Duration(hours: 48))),
      _daytime(lastOpen.add(const Duration(hours: 96))),
    ];

/// [t], or 19:00 when [t] falls at night (before 09:00 or after 21:00).
tz.TZDateTime _daytime(tz.TZDateTime t) {
  if (t.hour >= 9 && t.hour < 21) return t;
  final evening = tz.TZDateTime(t.location, t.year, t.month, t.day, 19);
  // After 21:00 that day's 19:00 has passed: the next day's.
  return t.hour >= 21 ? evening.add(const Duration(days: 1)) : evening;
}

/// When the pet calls for its next meal or drink: the moment a need will
/// show (`PetCare.nextNeedAt`), three hours on when one already shows, never
/// sooner than 30 minutes and never at night. Each feed, drink and return to
/// the app moves it, so it rings only for a pet really left waiting.
({tz.TZDateTime at, bool thirsty}) companionCareTime(
  PetCare care,
  tz.TZDateTime now,
) {
  final need = care.nextNeedAt(now);
  var at = need == null
      ? now.add(const Duration(hours: 3))
      : tz.TZDateTime.from(need, now.location);
  final soonest = now.add(const Duration(minutes: 30));
  if (at.isBefore(soonest)) at = soonest;
  at = _daytime(at);
  return (at: at, thirsty: care.hydration(at) <= care.fullness(at));
}

/// One call from the pet: when, and what it says.
typedef CompanionCareCall = ({tz.TZDateTime at, String title, String body});

/// The pet's calls while it is left alone (owner, 2026-10-13: «عاوز البوت
/// يديني تنبيهات أأكّلو علشان العملا يدخلوا كل يوم»): the first at its next
/// need ([companionCareTime]), then every morning (10:00) and evening
/// (19:00) for three days, sadder each time — one call left unanswered no
/// longer means silence. Each feed, drink and return reschedules them all,
/// so they only ring for a pet really left waiting. It is sad, never sick or
/// gone (the companion's mercy rule).
List<CompanionCareCall> companionCareCalls(
  PetCare care,
  tz.TZDateTime now, {
  required String name,
  required ZadL10n l10n,
}) {
  final first = companionCareTime(care, now);
  final calls = <CompanionCareCall>[
    (
      at: first.at,
      title: first.thirsty ? l10n.remPetThirsty(name) : l10n.remPetHungry(name),
      body: first.thirsty ? l10n.remPetThirstyBody : l10n.remPetHungryBody,
    ),
  ];
  final lines = <(String, String)>[
    (l10n.remPetCall1(name), l10n.remPetCall1Body),
    (l10n.remPetCall2(name), l10n.remPetCall2Body),
    (l10n.remPetCall3(name), l10n.remPetCall3Body),
    (l10n.remPetCall4(name), l10n.remPetCall4Body),
    (l10n.remPetCall5(name), l10n.remPetCall5Body),
    (l10n.remPetCall6(name), l10n.remPetCall6Body),
  ];
  final zone = now.location;
  var day = tz.TZDateTime(zone, first.at.year, first.at.month, first.at.day);
  var i = 0;
  while (i < lines.length) {
    for (final hour in const <int>[10, 19]) {
      if (i >= lines.length) break;
      final at = tz.TZDateTime(zone, day.year, day.month, day.day, hour);
      // At least six hours after the call before it.
      if (at.isBefore(calls.last.at.add(const Duration(hours: 6)))) continue;
      final (title, body) = lines[i++];
      calls.add((at: at, title: title, body: body));
    }
    day = tz.TZDateTime(zone, day.year, day.month, day.day + 1);
  }
  return calls;
}

int _stableId(String key) {
  // Stable across launches (String.hashCode is not): a 31-bit FNV-1a.
  var h = 0x811C9DC5;
  for (final c in utf8.encode(key)) {
    h = ((h ^ c) * 0x01000193) & 0x7FFFFFFF;
  }
  // Keep clear of the tasbih id and of the push ids (millisecond-based).
  return (h & 0x0FFFFFFF) | 0x10000000;
}

/// The medicines that get a daily reminder on the phone: the ones the
/// server's cron would remind about too ([Medicine.isScheduled]). Every
/// medicine with dose times used to get one — the owner's two finished
/// courses (nothing left, 2026-10-01) still rang at 01:00 and 13:00 every
/// day, though the pharmacy screen and the server had stopped asking.
Iterable<Medicine> medicinesToRemind(List<Medicine> medicines) =>
    medicines.where((m) => m.isScheduled);

/// The line of a dose alarm. A relative's medicine starts with whose it is.
String doseAlarmBody(Medicine m, ZadL10n l10n) {
  final person = m.forPerson?.trim() ?? '';
  final whose = person.isEmpty ? '' : '$person: ';
  return '$whose${l10n.remDoseBody(m.name)}';
}

/// The household's sleep window as last read, «bed,wake» in minutes.
const String _sleepKey = 'speech_sleep_window';

/// Whether [minute] of the day falls in the hours from [bed] to [wake].
bool inQuietHours(int minute, {required int bed, required int wake}) =>
    bed <= wake
    ? minute >= bed && minute < wake
    : minute >= bed || minute < wake;

/// The markets whose Arabic clips are the Saudi ones.
const Set<String> _gulfMarkets = <String>{'SA', 'AE', 'KW', 'QA', 'BH', 'OM'};

/// Which recording of a fixed sentence fits: `eg`, `sa`, `en` or `tr`.
String speechClipLanguage(String localeName, String? country) {
  if (!localeName.startsWith('ar')) return localeName.split('_').first;
  return localeName == 'ar_SA' || _gulfMarkets.contains(country) ? 'sa' : 'eg';
}

/// The recorded voice a dose at [minute] rings with, or null for a ring with
/// no words: the spoken switch off, a tone the customer picked, the
/// medicine's name asked for (the phone's voice says it), or a sleep hour.
String? doseRingVoice(
  AlertPrefs prefs, {
  required String localeName,
  required int minute,
  required int bed,
  required int wake,
  String? country,
}) {
  if (!prefs.isEnabledUnlessOff(AlertPrefs.voiceSpokenAlerts) ||
      prefs.notificationSoundUri != null ||
      prefs.isEnabled(AlertPrefs.sayMedicineName) ||
      inQuietHours(minute, bed: bed, wake: wake)) {
    return null;
  }
  final voice = speechClipLanguage(localeName, country);
  return kClipLanguages.contains(voice) ? voice : null;
}

/// What is said when the doses ring: one sentence a time of day, none for a
/// time inside the sleep hours (the ring is untouched either way). Without
/// [sayName] it names neither the medicine nor whose it is, and a recorded
/// clip of the same words may say it; a name only the phone's voice can say.
List<SpokenAlert> doseSpeech(
  Iterable<Medicine> medicines, {
  required ZadL10n l10n,
  required String zone,
  required int bed,
  required int wake,
  required bool sayName,
  String? country,
}) {
  final voice = speechClipLanguage(l10n.localeName, country);
  // A Gulf account on the Egyptian wording hears the Saudi clip, so the
  // phone's voice says the Saudi words too.
  final fixed = voice == 'sa' ? lookupZadL10n(kSaudiArabic) : l10n;
  final slots = <int, List<(int, Medicine)>>{};
  for (final m in medicinesToRemind(medicines.toList())) {
    for (final t in m.doseTimes) {
      final minute = t.hour * 60 + t.minute;
      if (inQuietHours(minute, bed: bed, wake: wake)) continue;
      (slots[minute] ??= <(int, Medicine)>[]).add((_stableId('${m.id}|$t'), m));
    }
  }
  String named(Medicine m) {
    final person = m.forPerson?.trim() ?? '';
    final whose = person.isEmpty ? '' : '$person: ';
    return '$whose${l10n.remDoseSpeechNamed(m.name)}';
  }

  return <SpokenAlert>[
    for (final MapEntry(key: minute, value: doses) in slots.entries)
      SpokenAlert(
        id: minute,
        watch: <int>[for (final (id, _) in doses) id],
        hour: minute ~/ 60,
        minute: minute % 60,
        zone: zone,
        text: sayName
            ? <String>[for (final (_, m) in doses) named(m)].join('. ')
            : fixed.remDoseSpeech,
        language: sayName ? l10n.localeName : fixed.localeName,
        clip: sayName ? null : 'zad_voice_medicine_$voice',
      ),
  ];
}

const String _holdKey = 'alert_hold_sent';

const int _alarmTestId = 0x7A000030;

/// Android's Notification.FLAG_INSISTENT: the sound repeats until answered.
const int _insistent = 4;

/// Whether Android lets the alarm reminders ring on time.
final FutureProvider<bool> exactAlarmGrantedProvider =
    FutureProvider.autoDispose<bool>(
      (ref) => ref.watch(localRemindersProvider).canScheduleExact(),
    );

/// Schedules and cancels the local reminders.
class LocalReminders {
  /// Wraps a provider container's reader.
  new(this._ref);

  final Ref _ref;

  /// Moves on [cancelAll], so a resync still running arms nothing after it.
  int _speechEpoch = 0;

  FlutterLocalNotificationsPlugin get _plugin => zadLocalNotifications;

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  tz.Location get _zone => tz.getLocation(_ref.read(accountTimeZoneProvider));

  /// Whether Android lets reminders ring on time («المنبهات الدقيقة»).
  Future<bool> canScheduleExact() async =>
      await _android?.canScheduleExactNotifications() ?? true;

  /// Opens the system's exact-alarm setting for this app. What is already
  /// scheduled stays inexact until it is scheduled again, so it is, once the
  /// customer is back.
  Future<void> requestExact() async {
    await _android?.requestExactAlarmsPermission();
    await resyncAll();
  }

  /// Asks for on-time ringing when Android has not granted it yet.
  Future<void> ensureExact() async {
    try {
      if (!await canScheduleExact()) await requestExact();
    } on Object catch (e) {
      debugPrint('exact alarm request skipped: $e');
    }
  }

  /// Rings the real alarm in five seconds, on the channel and the schedule the
  /// doses use. False when the phone blocks Zad's notifications.
  Future<bool> ringTest() async {
    if (!(await _android?.areNotificationsEnabled() ?? false)) return false;
    await _channels();
    await _plugin.zonedSchedule(
      id: _alarmTestId,
      title: _l.alarmNoticeTitle,
      body: _l.alarmTestBody,
      scheduledDate: tz.TZDateTime.now(_zone).add(const Duration(seconds: 5)),
      // What a dose at noon would ring.
      notificationDetails: _alarmDetails(voice: _doseVoice(12 * 60)),
      androidScheduleMode: await _mode(),
    );
    return true;
  }

  Future<AndroidScheduleMode> _mode() async {
    final exact = await _android?.canScheduleExactNotifications() ?? false;
    return exact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
  }

  /// The strings in the app's language: these show outside any screen.
  ZadL10n get _l => _ref.read(zadL10nProvider);

  /// The sleep window last read from the server, else the fixed quiet hours.
  ({int bed, int wake}) _sleepHours() {
    final parts = _ref
        .read(localStoreProvider)
        .device
        .get(_sleepKey)
        ?.split(',');
    return (
      bed: int.tryParse(parts?.first ?? '') ?? quietFromHour * 60,
      wake: int.tryParse(parts?.last ?? '') ?? quietUntilHour * 60,
    );
  }

  bool get _spokenOn => _ref
      .read(alertPrefsProvider)
      .isEnabledUnlessOff(AlertPrefs.voiceSpokenAlerts);

  String get _clipLanguage =>
      speechClipLanguage(_l.localeName, _ref.read(accountCountryProvider));

  String? _doseVoice(int minute) {
    final hours = _sleepHours();
    return doseRingVoice(
      _ref.read(alertPrefsProvider),
      localeName: _l.localeName,
      country: _ref.read(accountCountryProvider),
      minute: minute,
      bed: hours.bed,
      wake: hours.wake,
    );
  }

  Future<void> _channels() async {
    final android = _android;
    if (android == null) return;
    final prefs = _ref.read(alertPrefsProvider);
    List<AndroidNotificationChannel> existing;
    try {
      existing =
          await android.getNotificationChannels() ??
          const <AndroidNotificationChannel>[];
    } on Object {
      existing = const <AndroidNotificationChannel>[];
    }
    var maxExisting = -1;
    for (final c in existing) {
      if (!c.id.startsWith('zad_alarm_v')) continue;
      final n = int.tryParse(c.id.substring('zad_alarm_v'.length));
      if (n != null && n > maxExisting) maxExisting = n;
    }
    // Guard against reusing an old Android channel id after a box reset.
    if (prefs.notificationSoundUri != null &&
        maxExisting > prefs.notificationSoundVersion) {
      await prefs.saveNotificationSoundUri(
        prefs.notificationSoundUri,
        minVersion: maxExisting + 1,
      );
    }
    var active = alarmChannel(prefs, _l);
    try {
      await android.createNotificationChannel(active);
    } on Object catch (e) {
      // A picked file the system may not read: Zad's own tone instead.
      debugPrint('alarm sound refused: $e');
      await prefs.saveNotificationSoundUri(null);
      active = alarmChannel(prefs, _l);
      await android.createNotificationChannel(active);
    }
    await android.deleteNotificationChannel(channelId: _oldDoseChannel);
    final version = prefs.notificationSoundVersion;
    final l = _l;
    final language = _clipLanguage;
    final plain = prefs.notificationSoundUri == null;
    final stale = <String>{
      for (final c in existing)
        if (c.id.startsWith('zad_alarm_v') && c.id != active.id) c.id,
      if (version > 0 && 'zad_alarm_v${version - 1}' != active.id)
        'zad_alarm_v${version - 1}',
      // The old default rang the phone's alarm tone, silent on some phones.
      if (plain && 'zad_alarm_v$version' != active.id) 'zad_alarm_v$version',
      for (final other in kClipLanguages)
        if (other != language) medicineAlarmChannelId(other),
    };
    for (final id in stale) {
      await android.deleteNotificationChannel(channelId: id);
    }
    // A background isolate knows by their presence that Zad may speak.
    for (final moment in kVoiceMoments) {
      for (final other in kClipLanguages) {
        if (_spokenOn && other == language) {
          // A clip missing from the build must not stop the reminders.
          try {
            await android.createNotificationChannel(
              voiceChannel(moment, other, l),
            );
          } on Object catch (e) {
            debugPrint('voice channel $moment refused: $e');
          }
        } else {
          await android.deleteNotificationChannel(
            channelId: voiceChannelId(moment, other),
          );
        }
      }
    }
    for (final (id, name) in <(String, String)>[
      (_tasbihChannel, l.remChannelTasbih),
      (_companionChannel, l.remChannelPet),
      (_seasonChannel, l.remChannelSeason),
      (_documentChannel, l.remChannelDocument),
    ]) {
      await android.createNotificationChannel(
        AndroidNotificationChannel(id, name),
      );
    }
  }

  NotificationDetails _details(
    String channel,
    String name, {
    bool high = false,
    bool silent = false,
  }) => NotificationDetails(
    android: AndroidNotificationDetails(
      channel,
      name,
      importance: high ? Importance.high : Importance.defaultImportance,
      priority: high ? Priority.high : Priority.defaultPriority,
      icon: 'ic_stat_zad',
      silent: silent,
    ),
  );

  NotificationDetails _voiceDetails(String moment) {
    final channel = voiceChannel(moment, _clipLanguage, _l);
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channel.id,
        channel.name,
        importance: channel.importance,
        priority: Priority.high,
        sound: channel.sound,
        icon: 'ic_stat_zad',
      ),
    );
  }

  NotificationDetails _alarmDetails({
    List<AndroidNotificationAction>? actions,
    String? voice,
  }) {
    final channel = alarmChannel(
      _ref.read(alertPrefsProvider),
      _l,
      voice: voice,
    );
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channel.id,
        channel.name,
        importance: channel.importance,
        priority: Priority.max,
        category: AndroidNotificationCategory.alarm,
        sound: channel.sound,
        audioAttributesUsage: channel.audioAttributesUsage,
        icon: 'ic_stat_zad',
        actions: actions,
        // Rings on like an alarm, but not all day beside an empty room.
        additionalFlags: Int32List.fromList(<int>[_insistent]),
        timeoutAfter: const Duration(minutes: 5).inMilliseconds,
      ),
    );
  }

  /// Kotlin's PharmacyReminderReceiver buttons. showsUserInterface: logging
  /// a dose needs the signed-in session, which lives in the app, so a press
  /// brings it up and the dose is settled there (AlertsController).
  List<AndroidNotificationAction> get _doseActions =>
      <AndroidNotificationAction>[
        AndroidNotificationAction(
          kDoseTakenActionId,
          _l.remDoseTaken,
          showsUserInterface: true,
        ),
        AndroidNotificationAction(
          kDoseSnoozeActionId,
          _l.remDoseSnooze,
          showsUserInterface: true,
        ),
      ];

  /// Everything, from the data on the phone and a couple of small reads.
  Future<void> resyncAll() async {
    try {
      await _channels();
      // What rings as an alarm first: it is computed on the phone, and the
      // reads below can fail offline.
      await syncDoses(_ref.read(pharmacyRepositoryProvider).cached());
      await syncZadRings();
      try {
        await syncPrayer();
      } on Object catch (e) {
        debugPrint('prayer resync skipped: $e');
      }
      await syncTasbih();
      await syncSeasons();
      await syncDocuments();
      await syncCompanionNap();
    } on Object catch (e) {
      debugPrint('local reminders resync failed: $e');
    }
  }

  /// Cancels Zad's own scheduled alarm and timer rings, leaving doses,
  /// suhoor, prayer and all other reminders untouched.
  Future<void> cancelZadRings() async {
    try {
      final pending = await _plugin.pendingNotificationRequests();
      for (final p in pending) {
        if (isZadRingId(p.id)) {
          await _plugin.cancel(id: p.id);
        }
      }
    } on Object catch (e) {
      debugPrint('cancel zad rings skipped: $e');
    }
  }

  /// Re-schedules pending Zad rings on the current alarm channel so a tone
  /// change does not leave them on a deleted channel or the old tone.
  Future<void> syncZadRings() async {
    try {
      if (!_ref
          .read(alertPrefsProvider)
          .isEnabledUnlessOff(AlertPrefs.zadRing)) {
        return;
      }
      final pending = await _plugin.pendingNotificationRequests();
      final now = DateTime.now();
      final mode = await _mode();
      final actions = <AndroidNotificationAction>[
        AndroidNotificationAction(
          kAlarmCancelActionId,
          _l.commonCancel,
          showsUserInterface: true,
        ),
      ];
      for (final p in pending) {
        if (!isZadRingId(p.id)) continue;
        final alarm = alarmFromPayload(p.payload);
        final ring = alarm == null
            ? timerRingFromPayload(p.payload, now: now)
            : alarmRings(
                alarm,
                now: now,
              ).where((r) => r.id == p.id).firstOrNull;
        if (ring == null) continue;
        await _plugin.zonedSchedule(
          id: ring.id,
          title: p.title ?? _l.alarmNoticeTitle,
          body: p.body ?? _l.alarmChannelName,
          scheduledDate: ring.at,
          notificationDetails: _alarmDetails(actions: actions),
          androidScheduleMode: mode,
          matchDateTimeComponents: ring.weekly
              ? DateTimeComponents.dayOfWeekAndTime
              : null,
          payload: p.payload,
        );
      }
    } on Object catch (e) {
      debugPrint('zad ring resync skipped: $e');
    }
  }

  /// Kotlin's `rescheduleAll`: a daily reminder per dose, the old ones gone.
  Future<void> syncDoses(List<Medicine> medicines) async {
    final device = _ref.read(localStoreProvider).device;
    final previous = <int>{
      for (final v in (jsonDecode(device.get(_doseIdsKey) ?? '[]') as List))
        (v as num).toInt(),
    };
    final mode = await _mode();
    final zone = _zone;
    final now = tz.TZDateTime.now(zone);
    final scheduled = <int>{};
    for (final m in medicinesToRemind(medicines)) {
      for (final t in m.doseTimes) {
        final id = _stableId('${m.id}|$t');
        var at = tz.TZDateTime(
          zone,
          now.year,
          now.month,
          now.day,
          t.hour,
          t.minute,
        );
        if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
        try {
          await _plugin.zonedSchedule(
            id: id,
            title: _l.remDoseTitle,
            body: doseAlarmBody(m, _l),
            scheduledDate: at,
            notificationDetails: _alarmDetails(
              actions: _doseActions,
              voice: _doseVoice(t.hour * 60 + t.minute),
            ),
            androidScheduleMode: mode,
            matchDateTimeComponents: DateTimeComponents.time,
            // Names the slot, so «أخدتها» / «أجّل» answer this exact dose.
            payload: dosePayload(m.id, t.wireName),
          );
          scheduled.add(id);
        } on Object catch (e) {
          debugPrint('dose reminder ${m.name} $t failed: $e');
        }
      }
    }
    for (final stale in previous.difference(scheduled)) {
      await _plugin.cancel(id: stale);
    }
    await device.put(_doseIdsKey, jsonEncode(scheduled.toList()));
    await syncDoseSpeech(medicines);
  }

  /// The sentences said over the dose alarms (`ZadSpeakReceiver`), replaced
  /// whole: a dose cancelled or edited, or the switch off, leaves nothing.
  /// Armed from the sleep window on the phone; if the server's differs, the
  /// doses and prayers are scheduled again. Without [medicines], the ones on
  /// the phone.
  Future<void> syncDoseSpeech([List<Medicine>? medicines]) async {
    final epoch = _speechEpoch;
    try {
      final speaker = _ref.read(spokenAlertsProvider);
      final prefs = _ref.read(alertPrefsProvider);
      if (!prefs.isEnabledUnlessOff(AlertPrefs.voiceSpokenAlerts)) {
        await speaker.replace(kDoseSpeechGroup, const <SpokenAlert>[]);
        return;
      }
      final list = medicines ?? _ref.read(pharmacyRepositoryProvider).cached();
      final device = _ref.read(localStoreProvider).device;
      final sayName = prefs.isEnabled(AlertPrefs.sayMedicineName);
      // With Zad's tone the clip is in the ring itself: never two voices.
      final spoken = sayName || prefs.notificationSoundUri != null;
      Future<void> arm() async {
        if (epoch != _speechEpoch) return;
        final hours = _sleepHours();
        await speaker.replace(
          kDoseSpeechGroup,
          spoken
              ? doseSpeech(
                  list,
                  l10n: _l,
                  zone: _ref.read(accountTimeZoneProvider),
                  bed: hours.bed,
                  wake: hours.wake,
                  sayName: sayName,
                  country: _ref.read(accountCountryProvider),
                )
              : const <SpokenAlert>[],
        );
      }

      final cached = device.get(_sleepKey);
      await arm();
      final String? fresh;
      try {
        final read = await _ref
            .read(suhoorRepositoryProvider)
            .sleepWindow()
            .timeout(kScreenReadTimeout);
        fresh = read == null ? null : '${read.bed},${read.wake}';
      } on Object {
        return; // Offline: what is on the phone stands.
      }
      if (fresh == cached || epoch != _speechEpoch) return;
      await (fresh == null
          ? device.delete(_sleepKey)
          : device.put(_sleepKey, fresh));
      await arm();
      // Which rings speak follows the window: schedule them again.
      await syncDoses(list);
      await syncPrayer();
    } on Object catch (e) {
      debugPrint('dose speech skipped: ${e.runtimeType}');
    }
  }

  /// «زادو نام مستنيك»: rescheduled on every open, so it rings only after two
  /// days (and four) away. Off with «رفيق زاد يناديني لو غبت» in settings.
  Future<void> syncCompanionNap() async {
    // Called on every return to the app, outside resyncAll's guard: a
    // missing plugin (tests, a device without notifications) must not throw.
    try {
      await _scheduleCompanionNap();
    } on Object catch (e) {
      debugPrint('companion nap reminder skipped: $e');
    }
  }

  Future<void> _scheduleCompanionNap() async {
    await _plugin.cancel(id: _napFirstId);
    await _plugin.cancel(id: _napSecondId);
    if (!_ref
        .read(alertPrefsProvider)
        .isEnabledUnlessOff(AlertPrefs.companionNap)) {
      return;
    }
    final name = _ref.read(companionProvider).value?.persona.name ?? 'زادو';
    final times = companionNapTimes(tz.TZDateTime.now(_zone));
    final texts = <(String, String)>[
      (_l.remNap1(name), _l.remNap1Body),
      (_l.remNap2(name), _l.remNap2Body),
    ];
    for (var i = 0; i < times.length; i++) {
      await _plugin.zonedSchedule(
        id: i == 0 ? _napFirstId : _napSecondId,
        title: texts[i].$1,
        body: texts[i].$2,
        scheduledDate: times[i],
        notificationDetails: _details(_companionChannel, _l.remChannelPet),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: payloadFor(AlertDestination.home),
      );
    }
  }

  /// «🍎 زادو جعان» and the follow-ups after it (`companionCareCalls`).
  Future<void> syncCompanionCare(PetCare? care) async {
    // Called on every feed and every return, outside resyncAll's guard.
    try {
      for (final id in <int>[_careId, ..._careFollowUpIds]) {
        await _plugin.cancel(id: id);
      }
      if (care == null ||
          !_ref
              .read(alertPrefsProvider)
              .isEnabledUnlessOff(AlertPrefs.companionCare)) {
        return;
      }
      final name = _ref.read(companionProvider).value?.persona.name ?? 'زادو';
      final calls = companionCareCalls(
        care,
        tz.TZDateTime.now(_zone),
        name: name,
        l10n: _l,
      );
      final ids = <int>[_careId, ..._careFollowUpIds];
      for (var i = 0; i < calls.length && i < ids.length; i++) {
        await _plugin.zonedSchedule(
          id: ids[i],
          title: calls[i].title,
          body: calls[i].body,
          scheduledDate: calls[i].at,
          notificationDetails: _details(_companionChannel, _l.remChannelPet),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: payloadFor(AlertDestination.home),
        );
      }
    } on Object catch (e) {
      debugPrint('companion care reminder skipped: $e');
    }
  }

  /// The next 17:00 — today's only if the member has not said tasbih today.
  Future<void> syncTasbih({bool doneToday = false}) async {
    // Kotlin's TasbihaReminderWorker: nothing unless «تذكير التسبيح» is on.
    if (!_ref.read(alertPrefsProvider).isEnabled(AlertPrefs.tasbihReminder)) {
      await _plugin.cancel(id: _tasbihId);
      return;
    }
    final zone = _zone;
    final now = tz.TZDateTime.now(zone);
    var done = doneToday;
    if (!done) {
      try {
        final family = _ref.read(familyControllerProvider).family;
        final client = _ref.read(supabaseClientProvider);
        final uid = client.auth.currentUser?.id;
        if (family == null || uid == null) {
          await _plugin.cancel(id: _tasbihId);
          return;
        }
        final rows = await client
            .from('family_tasbiha')
            .select('last_tasbih_at')
            .eq('family_id', family.id)
            .eq('user_id', uid);
        for (final r in rows) {
          final last = DateTime.tryParse('${r['last_tasbih_at']}');
          if (last == null) continue;
          final local = tz.TZDateTime.from(last, zone);
          if (local.year == now.year &&
              local.month == now.month &&
              local.day == now.day) {
            done = true;
          }
        }
      } on Object catch (e) {
        debugPrint('tasbih reminder read failed: $e');
      }
    }
    var at = tz.TZDateTime(zone, now.year, now.month, now.day, 17);
    if (done || !at.isAfter(now)) at = at.add(const Duration(days: 1));
    await _plugin.zonedSchedule(
      id: _tasbihId,
      title: _l.remTasbihTitle,
      body: _l.remTasbihBody,
      scheduledDate: at,
      notificationDetails: _details(_tasbihChannel, _l.remChannelTasbih),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: payloadFor(AlertDestination.home),
    );
  }

  /// Prayer, iftar, suhoor and water reminders for the coming week, for whoever
  /// turned them on (item 48). Computed from the point already on the device.
  /// Suhoor rings at the household's time when there is one.
  Future<void> syncPrayer() async {
    final store = _ref.read(prayerStoreProvider);
    final settings = store.settings();
    for (var i = 0; i < 7; i++) {
      await _plugin.cancel(id: _stableId('prayer|iftar|$i'));
      await _plugin.cancel(id: _stableId('prayer|suhoor|$i'));
      for (final slot in kPrayerAlertSlots) {
        await _plugin.cancel(id: _stableId('${PrayerRing.keyOf(slot, i)}|pre'));
      }
      for (final slot in kPrayerAlertSlots) {
        await _plugin.cancel(id: _stableId(PrayerRing.keyOf(slot, i)));
      }
    }
    // From -1: tonight's water can belong to yesterday's fast.
    for (var i = -1; i < 7; i++) {
      for (var k = 0; k < 4; k++) {
        await _plugin.cancel(id: _stableId('prayer|water|$i|$k'));
      }
    }
    await _syncAlertHold(settings, store.savedPoint().at);
    // Prayer mode (4.20): "not now" silences them; null = never asked.
    final asked = _ref.read(settingsRepositoryProvider).cached()?.prayerMode;
    if (!prayerRemindersAllowed(prayerMode: asked)) {
      return;
    }
    if (!settings.iftarAlert &&
        !settings.suhoorAlert &&
        !settings.waterAlert &&
        settings.prayerAlerts.isEmpty) {
      return;
    }
    final suhoors = _ref.read(suhoorRepositoryProvider);
    if (settings.suhoorAlert) await suhoors.refreshHouseholdTime();
    final household = suhoors.cachedHouseholdTime();
    final l = _ref.read(zadL10nProvider);
    await _android?.createNotificationChannel(
      AndroidNotificationChannel(
        _prayerChannel,
        l.prayerChannel,
        importance: Importance.high,
      ),
    );
    final zone = _zone;
    final now = tz.TZDateTime.now(zone);
    final mode = await _mode();
    final point = store.savedPoint().at;
    final country = _ref.read(accountCountryProvider);
    Map<PrayerSlot, DateTime> dayTimes(int i) => prayerDay(
      day: DateTime(now.year, now.month, now.day + i),
      at: point,
      country: country,
      settings: settings,
    );
    final names = <PrayerSlot, String>{
      PrayerSlot.fajr: l.prayerFajr,
      PrayerSlot.dhuhr: l.prayerDhuhr,
      PrayerSlot.asr: l.prayerAsr,
      PrayerSlot.maghrib: l.prayerMaghrib,
      PrayerSlot.isha: l.prayerIsha,
    };
    final salah = <String, PrayerRing>{
      for (final r in prayerRings(
        settings: settings,
        now: now,
        timesOf: dayTimes,
      ))
        r.key: r,
    };
    for (var i = settings.waterAlert ? -1 : 0; i < 7; i++) {
      final times = dayTimes(i);
      final day = DateTime(now.year, now.month, now.day + i);
      final rings = <(String, String, String, DateTime)>[
        for (final slot in kPrayerAlertSlots)
          if (salah[PrayerRing.keyOf(slot, i)] case final r?)
            (r.key, l.prayerSalahTitle(names[slot]!), l.prayerSalahBody, r.at),
        if (settings.fullLevel)
          for (final slot in kPrayerAlertSlots)
            if (slot != PrayerSlot.fajr)
              if (salah[PrayerRing.keyOf(slot, i)] case final r?)
                (
                  '${r.key}|pre',
                  l.prayerSalahTitle(names[slot]!),
                  l.prayerSalahPreBody,
                  r.at.subtract(const Duration(minutes: 10)),
                ),
        if (settings.waterAlert && settings.fastingOn(day))
          for (final (k, at) in waterTimes(
            times[PrayerSlot.maghrib]!,
            dayTimes(i + 1)[PrayerSlot.fajr]!,
          ).indexed)
            ('prayer|water|$i|$k', l.rmWaterTitle, l.rmWaterBody, at),
        if (settings.iftarAlert && i >= 0)
          (
            'prayer|iftar|$i',
            l.prayerIftarTitle,
            l.prayerIftarBody,
            times[PrayerSlot.maghrib]!,
          ),
        if (settings.suhoorAlert && i >= 0)
          (
            'prayer|suhoor|$i',
            l.prayerSuhoorTitle,
            l.prayerSuhoorBody,
            suhoorRing(
              tz.TZDateTime.from(times[PrayerSlot.fajr]!, zone),
              household,
            ),
          ),
      ];
      for (final (key, title, body, instant) in rings) {
        final at = tz.TZDateTime.from(instant, zone);
        if (!at.isAfter(now)) continue;
        try {
          // At its own time, outside the sleep hours, a salah says itself.
          final hours = _sleepHours();
          final says =
              salah.containsKey(key) &&
              _spokenOn &&
              kClipLanguages.contains(_clipLanguage) &&
              !inQuietHours(
                at.hour * 60 + at.minute,
                bed: hours.bed,
                wake: hours.wake,
              );
          await _plugin.zonedSchedule(
            id: _stableId(key),
            title: title,
            body: body,
            scheduledDate: at,
            notificationDetails: key.startsWith('prayer|suhoor|')
                ? _alarmDetails()
                : says
                ? _voiceDetails('prayer')
                : _details(
                    _prayerChannel,
                    l.prayerChannel,
                    high: true,
                    // Salah rings are quiet unless full level: sound only at
                    // the time, never for Fajr or the 10-minute notice.
                    silent:
                        (salah.containsKey(key) || key.endsWith('|pre')) &&
                        !(settings.fullLevel &&
                            salah.containsKey(key) &&
                            !key.contains('|fajr|')),
                  ),
            androidScheduleMode: mode,
            payload: payloadFor(AlertDestination.home),
          );
        } on Object catch (e) {
          debugPrint('prayer reminder $key failed: $e');
        }
      }
    }
  }

  /// Tells the server which hours of a fast Zad's non-urgent alerts wait
  /// through: two clock times and a last day, never the position. Sent only
  /// when it changes; a child's account sends nothing (item 48).
  Future<void> _syncAlertHold(PrayerSettings settings, GeoPoint point) async {
    if (_ref.read(isChildRoleProvider)) return;
    try {
      final zone = _zone;
      final now = tz.TZDateTime.now(zone);
      final country = _ref.read(accountCountryProvider);
      int minutes(DateTime t) {
        final local = tz.TZDateTime.from(t, zone);
        return local.hour * 60 + local.minute;
      }

      final days = <({int fajr, int maghrib})>[];
      DateTime? until;
      for (var i = 0; i < 7; i++) {
        final day = DateTime(now.year, now.month, now.day + i);
        if (!settings.fastingOn(day)) break;
        final times = prayerDay(
          day: day,
          at: point,
          country: country,
          settings: settings,
        );
        days.add((
          fajr: minutes(times[PrayerSlot.fajr]!),
          maghrib: minutes(times[PrayerSlot.maghrib]!),
        ));
        until = day;
      }
      final window = alertHoldWindow(days);
      final params = <String, dynamic>{
        'p_from': window == null ? null : clockText(window.from),
        'p_to': window == null ? null : clockText(window.to),
        'p_until': until?.toIso8601String().substring(0, 10),
      };
      final device = _ref.read(localStoreProvider).device;
      final sent = device.get(_holdKey);
      // Never fasted on this phone: nothing to clear.
      if (window == null && sent == null) return;
      final next = jsonEncode(params);
      if (sent == next) return;
      await _ref
          .read(supabaseClientProvider)
          .rpc<dynamic>('zad_set_alert_hold', params: params);
      await device.put(_holdKey, next);
    } on Object catch (e) {
      debugPrint('alert hold sync failed: $e');
    }
  }

  /// One reminder per upcoming season, 30 days ahead, once a year.
  Future<void> syncSeasons() async {
    final client = _ref.read(supabaseClientProvider);
    final device = _ref.read(localStoreProvider).device;
    final familyId = _ref.read(familyControllerProvider).family?.id;
    final zone = _zone;
    final now = tz.TZDateTime.now(zone);
    final events = await client.from('seasonal_events').select();
    final windows = await client.from('seasonal_event_windows').select();
    for (final e in events) {
      final fam = e['family_id'];
      if (fam != null && '$fam' != familyId) continue;
      final id = '${e['id']}';
      DateTime? start;
      if (e['is_recurring'] == true) {
        for (final w in windows.where((w) => '${w['event_id']}' == id)) {
          final s = DateTime.tryParse('${w['start_date']}');
          if (s != null &&
              s.isAfter(now) &&
              (start == null || s.isBefore(start))) {
            start = s;
          }
        }
      } else {
        start = DateTime.tryParse('${e['start_date']}');
      }
      if (start == null || !start.isAfter(now)) continue;
      final key = '$_seasonKeyPrefix$id-${start.year}';
      if (device.get(key) != null) continue;
      final name = switch (e['slug']) {
        'ramadan' => _l.remSeasonRamadan,
        'eid_al_fitr' => _l.remSeasonFitr,
        'eid_al_adha' => _l.remSeasonAdha,
        'back_to_school' => _l.remSeasonSchool,
        _ => '${e['name']}',
      };
      final from = tz.TZDateTime.from(
        start,
        zone,
      ).subtract(const Duration(days: 30));
      var at = tz.TZDateTime(zone, from.year, from.month, from.day, 9);
      if (!at.isAfter(now)) {
        at = tz.TZDateTime(zone, now.year, now.month, now.day, 9);
        if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
      }
      await _plugin.zonedSchedule(
        id: _stableId(key),
        title: _l.remSeasonTitle(name),
        body: _l.remSeasonBody(name),
        scheduledDate: at,
        notificationDetails: _details(_seasonChannel, _l.remChannelSeason),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: payloadFor(AlertDestination.home),
      );
      await device.put(key, at.toIso8601String());
    }
  }

  /// One reminder per document stage still ahead, 10:00 that day; the ones
  /// for a document deleted or renewed are cancelled. [documents] when the
  /// caller has them (the screen, right after a change); read otherwise.
  Future<void> syncDocuments([List<ImportantDocument>? documents]) async {
    final device = _ref.read(localStoreProvider).device;
    final client = _ref.read(supabaseClientProvider);
    final userId = client.auth.currentUser?.id;
    if (userId == null) return;
    var docs = documents;
    if (docs == null) {
      final rows = await client
          .from('zad_documents')
          .select('id,kind,holder,label,expires_on')
          .eq('user_id', userId);
      docs = <ImportantDocument>[
        for (final r in rows) ?ImportantDocument.fromRow(r),
      ];
    }
    final previous = <int>{
      for (final v in (jsonDecode(device.get(_documentIdsKey) ?? '[]') as List))
        (v as num).toInt(),
    };
    final zone = _zone;
    final now = tz.TZDateTime.now(zone);
    final scheduled = <int>{};
    for (final d in docs) {
      for (final (stage, day) in d.reminderDays(now)) {
        final at = tz.TZDateTime(zone, day.year, day.month, day.day, 10);
        if (!at.isAfter(now)) continue;
        // The date is in the key: a renewal's reminders replace the old ones.
        final id = _stableId('document|${d.id}|${d.expiresOnIso}|$stage');
        final document = d.holder.isEmpty
            ? d.title
            : _l.remDocOwned(d.title, d.holder);
        try {
          await _plugin.zonedSchedule(
            id: id,
            title: stage == 0
                ? _l.remDocToday(document)
                : _l.remDocInDays(document, stage),
            body: stage == 180
                ? _l.remDocPassportBody
                : _l.remDocBody(d.expiresOnIso),
            scheduledDate: at,
            notificationDetails: _details(
              _documentChannel,
              _l.remChannelDocument,
            ),
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            payload: payloadFor(AlertDestination.home),
          );
          scheduled.add(id);
        } on Object catch (e) {
          debugPrint('document reminder ${d.title} $stage failed: $e');
        }
      }
    }
    for (final stale in previous.difference(scheduled)) {
      await _plugin.cancel(id: stale);
    }
    await device.put(_documentIdsKey, jsonEncode(scheduled.toList()));
  }

  /// The one reminder of «حاجتي أنا», at 10:00 on [day]; null cancels it.
  /// [text] must say nothing: it shows on a locked screen, and it is also the
  /// channel's name in the system's settings.
  Future<void> syncPrivateReminder(DateTime? day, String text) async {
    try {
      await _plugin.cancel(id: _privateId);
      if (day == null) return;
      final zone = _zone;
      final at = tz.TZDateTime(zone, day.year, day.month, day.day, 10);
      if (!at.isAfter(tz.TZDateTime.now(zone))) return;
      await _plugin.zonedSchedule(
        id: _privateId,
        title: 'Zad',
        body: text,
        scheduledDate: at,
        notificationDetails: _details(_privateChannel, text),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: payloadFor(AlertDestination.home),
      );
    } on Object catch (e) {
      debugPrint('private reminder skipped: $e');
    }
  }

  /// «افتح كذا» for something that was on and stopped (item 61): one
  /// notification, in the daytime two hours on, so a switch turned back on
  /// meanwhile takes it back. Without [title] it is only cancelled.
  Future<void> syncActivationReminder(
    int slot, {
    String? title,
    String? body,
  }) async {
    try {
      final id = _activationFirstId + slot;
      await _plugin.cancel(id: id);
      if (title == null || body == null) return;
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: _daytime(
          tz.TZDateTime.now(_zone).add(const Duration(hours: 2)),
        ),
        notificationDetails: _details(
          _activationChannel,
          _ref.read(zadL10nProvider).zadStatusTitle,
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: payloadFor(AlertDestination.home),
      );
    } on Object catch (e) {
      debugPrint('activation reminder skipped: $e');
    }
  }

  /// Kotlin's `cancelAll` before an account leaves the phone.
  Future<void> cancelAll() async {
    final device = _ref.read(localStoreProvider).device;
    // First: no sentence of this account may stay, whatever fails after.
    _speechEpoch++;
    await _ref.read(spokenAlertsProvider).clear();
    await device.delete(_sleepKey);
    await _plugin.cancelAll();
    await device.delete(_doseIdsKey);
    await device.delete(_documentIdsKey);
    await device.delete(_activationStateKey);
    for (final k in device.keys.whereType<String>().toList()) {
      if (k.startsWith(_seasonKeyPrefix)) await device.delete(k);
    }
  }
}

/// The reminders.
final localRemindersProvider = Provider<LocalReminders>(LocalReminders.new);
