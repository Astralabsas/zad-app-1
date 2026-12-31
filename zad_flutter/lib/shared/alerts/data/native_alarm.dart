/// The phone's own alarm and countdown timer (ZAD_PLAN 1.14, 8.4).
///
/// zad-brain sends a data-only push `{action: SET_NATIVE_ALARM, hour, minute,
/// label, days}` or `{action: SET_NATIVE_TIMER, durationSeconds, label}`. With
/// the app open the clock action runs at once; with it closed Android forbids
/// starting the clock from the background, so a notification asks for a tap
/// and the tap sets it. Behind [kNativeAlarmEnabled]: off, the push is ignored
/// exactly as before.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:zad/core/l10n/l10n.dart';

/// On in every build: the server asks only while its own `ZAD_NATIVE_ALARM`
/// is on. `--dart-define=ZAD_NATIVE_ALARM=false` turns the handler off.
const bool kNativeAlarmEnabled = bool.fromEnvironment(
  'ZAD_NATIVE_ALARM',
  defaultValue: true,
);

/// The push's `action` value for alarms.
const String kSetNativeAlarmAction = 'SET_NATIVE_ALARM';

/// The push's `action` value for countdown timers (ZAD_PLAN 8.4).
const String kSetNativeTimerAction = 'SET_NATIVE_TIMER';

/// The «إلغاء» button on Zad's own ring.
const String kAlarmCancelActionId = 'zad_alarm_cancel';

/// Prefix of a notification payload that carries an alarm request.
const String kNativeAlarmPayloadPrefix = 'nativeAlarm:';

/// Prefix of a notification payload that carries a timer request.
const String kNativeTimerPayloadPrefix = 'nativeTimer:';

/// Minimum countdown timer duration in seconds (1 second).
const int kMinNativeTimerSeconds = 1;

/// Maximum countdown timer duration in seconds (24 hours).
const int kMaxNativeTimerSeconds = 86400;

const int _kMaxLabelLength = 80;

/// Arabic-Indic digits for Arabic only.
String _inDigitsOf(ZadL10n l10n, String time) =>
    l10n.localeName.startsWith('ar') ? _toArabicDigits(time) : time;

const String _arabicDigits = '٠١٢٣٤٥٦٧٨٩'; // l10n: data

String _toArabicDigits(String s) => s.split('').map((c) {
  final d = int.tryParse(c);
  return d == null ? c : _arabicDigits[d];
}).join();

const MethodChannel _channel = MethodChannel('zad/alarm');

/// One alarm to set. [days] are java.util.Calendar ints (Sunday 1 … Saturday
/// 7); empty means once.
@immutable
class AlarmRequest {
  /// Creates a request.
  const new({
    required this.hour,
    required this.minute,
    required this.label,
    this.days = const <int>[],
    this.zone,
  });

  /// 0-23.
  final int hour;

  /// 0-59.
  final int minute;

  /// The alarm's name.
  final String label;

  /// Calendar day ints, empty for a one-off alarm.
  final List<int> days;

  /// The account's time zone (`data.tz`), or null from an older server.
  final String? zone;

  /// «زاد هيرن الساعة …»: Zad rings by itself, a tap also sets the clock.
  String ringText(ZadL10n l10n) => l10n.alarmNoticeZadRings(
    _inDigitsOf(l10n, '$hour:${minute.toString().padLeft(2, '0')}'),
  );

  /// The notification body for a closed app («Tap to set the alarm for 6:00»).
  String noticeText(ZadL10n l10n) {
    final time = '$hour:${minute.toString().padLeft(2, '0')}';
    return l10n.alarmNoticeBody(_inDigitsOf(l10n, time));
  }

  /// A payload for a notification tap.
  String toPayload() {
    final json = jsonEncode(<String, Object>{
      'hour': hour,
      'minute': minute,
      'label': label,
      'days': days,
      'tz': ?zone,
    });
    return '$kNativeAlarmPayloadPrefix$json';
  }

  @override
  bool operator ==(Object other) =>
      other is AlarmRequest &&
      other.hour == hour &&
      other.minute == minute &&
      other.label == label &&
      listEquals(other.days, days) &&
      other.zone == zone;

  @override
  int get hashCode =>
      Object.hash(hour, minute, label, Object.hashAll(days), zone);
}

// The server's days: 1 = Monday … 7 = Sunday. Calendar: Sunday 1 … Saturday 7.
int _calendarFromServer(int n) => n == 7 ? 1 : n + 1;

const Map<String, int> _dayNames = <String, int>{
  'sun': 1,
  'sunday': 1,
  'mon': 2,
  'monday': 2,
  'tue': 3,
  'tuesday': 3,
  'wed': 4,
  'wednesday': 4,
  'thu': 5,
  'thursday': 5,
  'fri': 6,
  'friday': 6,
  'sat': 7,
  'saturday': 7,
};

int? _intOf(Object? v) => switch (v) {
  final int i => i,
  final String s => int.tryParse(s.trim()),
  _ => null,
};

String? _zoneOf(Object? v) {
  final zone = v?.toString().trim() ?? '';
  return zone.isEmpty ? null : zone;
}

/// One ring of Zad's own: `weekly` repeats on `at`'s weekday.
typedef AlarmRing = ({int id, tz.TZDateTime at, bool weekly});

const int _ringBase = 0x7B000000;
const int _ringSpan = 0x01000000;

const int _timerRingBase = 0x7C000000;

/// Whether [id] belongs to Zad's own closed-app alarm or timer rings (and not
/// doses, prayer, tasbih, pet or test reminders).
bool isZadRingId(int id) =>
    (id >= _ringBase && id < _ringBase + _ringSpan) ||
    (id >= _timerRingBase && id < _timerRingBase + _ringSpan);

// The same alarm asked again replaces its ring. Day 0 is the one-off.
int _ringId(AlarmRequest r, int day) =>
    _ringBase + ((r.hour * 60 + r.minute) << 3) + day;

/// Every id [request]'s ring may have been scheduled under.
List<int> ringIdsOf(AlarmRequest request) => <int>[
  _ringId(request, 0),
  for (final day in request.days) _ringId(request, day),
];

/// When Zad itself rings for [request]. In the account's zone when the push
/// named it; without one, once, by the phone's clock. Repeating days need the
/// zone. The time zone data must be loaded for a named zone.
List<AlarmRing> alarmRings(AlarmRequest request, {required DateTime now}) {
  tz.Location? location;
  if (request.zone case final zone?) {
    try {
      location = tz.getLocation(zone);
    } on Object {
      location = null;
    }
  }
  if (location == null) {
    var at = DateTime(
      now.year,
      now.month,
      now.day,
      request.hour,
      request.minute,
    );
    if (!at.isAfter(now)) {
      at = DateTime(
        now.year,
        now.month,
        now.day + 1,
        request.hour,
        request.minute,
      );
    }
    return <AlarmRing>[
      (
        id: _ringId(request, 0),
        at: tz.TZDateTime.from(at, tz.UTC),
        weekly: false,
      ),
    ];
  }
  final here = tz.TZDateTime.from(now, location);
  tz.TZDateTime on(int ahead) => tz.TZDateTime(
    location!,
    here.year,
    here.month,
    here.day + ahead,
    request.hour,
    request.minute,
  );
  tz.TZDateTime next(bool Function(tz.TZDateTime at) fits) {
    for (var i = 0; i < 8; i++) {
      final at = on(i);
      if (at.isAfter(here) && fits(at)) return at;
    }
    return on(1);
  }

  if (request.days.isEmpty) {
    return <AlarmRing>[
      (id: _ringId(request, 0), at: next((_) => true), weekly: false),
    ];
  }
  return <AlarmRing>[
    // Calendar days: Sunday 1 … Saturday 7.
    for (final day in request.days)
      (
        id: _ringId(request, day),
        at: next((at) => at.weekday % 7 + 1 == day),
        weekly: true,
      ),
  ];
}

/// A countdown's ring id.
int timerRingId(NativeTimerRequest request) =>
    _timerRingBase + request.durationSeconds;

/// When Zad itself rings for a countdown asked for at [now].
AlarmRing timerRing(NativeTimerRequest request, {required DateTime now}) => (
  id: timerRingId(request),
  at: tz.TZDateTime.from(
    now.add(Duration(seconds: request.durationSeconds)),
    tz.UTC,
  ),
  weekly: false,
);

/// Reads the push's data into a request; null when it is not a valid alarm
/// ask (wrong action, hour outside 0-23, minute outside 0-59, a day it does
/// not know). `days` is a JSON list as the server sends it: numbers 1-7
/// (Monday first) or English day names.
AlarmRequest? parseNativeAlarm(Map<String, dynamic> data) {
  if (data['action'] != kSetNativeAlarmAction) return null;
  final hour = _intOf(data['hour']);
  final minute = _intOf(data['minute']);
  if (hour == null || hour < 0 || hour > 23) return null;
  if (minute == null || minute < 0 || minute > 59) return null;
  final label = (data['label']?.toString() ?? '').trim();
  final days = <int>[];
  final raw = data['days'];
  if (raw != null && raw.toString().isNotEmpty) {
    Object? decoded = raw;
    if (raw is String) {
      try {
        decoded = jsonDecode(raw);
      } on FormatException {
        return null;
      }
    }
    if (decoded is! List) return null;
    for (final d in decoded) {
      final n = _intOf(d);
      final int? cal;
      if (n != null) {
        cal = (n >= 1 && n <= 7) ? _calendarFromServer(n) : null;
      } else {
        cal = d is String ? _dayNames[d.trim().toLowerCase()] : null;
      }
      if (cal == null) return null;
      if (!days.contains(cal)) days.add(cal);
    }
  }
  return AlarmRequest(
    hour: hour,
    minute: minute,
    label: label,
    days: days,
    zone: _zoneOf(data['tz']),
  );
}

/// The request inside a notification payload, or null when it is not one.
AlarmRequest? alarmFromPayload(String? payload) {
  if (payload == null || !payload.startsWith(kNativeAlarmPayloadPrefix)) {
    return null;
  }
  try {
    final m = jsonDecode(payload.substring(kNativeAlarmPayloadPrefix.length));
    if (m is! Map) return null;
    final days = <int>[
      for (final d in (m['days'] as List? ?? const <Object>[]))
        if (d is int && d >= 1 && d <= 7) d,
    ];
    final hour = m['hour'];
    final minute = m['minute'];
    if (hour is! int || hour < 0 || hour > 23) return null;
    if (minute is! int || minute < 0 || minute > 59) return null;
    return AlarmRequest(
      hour: hour,
      minute: minute,
      label: m['label']?.toString() ?? '',
      days: days,
      zone: _zoneOf(m['tz']),
    );
  } on Object {
    return null;
  }
}

/// Sets the phone's alarm; false when it cannot be (no clock app, not
/// Android, a test host). Never throws. iPhone: no-op until the iPhone app
/// has its own alarm path (iOS parity).
Future<bool> setNativeAlarm(AlarmRequest request, {String? ringtoneUri}) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
  try {
    final tone = ringtoneUri?.trim();
    return await _channel.invokeMethod<bool>('setAlarm', <String, Object>{
          'hour': request.hour,
          'minute': request.minute,
          'label': request.label,
          'days': request.days,
          if (tone != null && tone.isNotEmpty) 'ringtone': tone,
        }) ??
        false;
  } on Object {
    return false;
  }
}

/// Handles a push as an alarm ask. False when it is not one, or the flag is
/// off: the caller then treats it exactly as before. True when consumed: set
/// at once with the app open ([inForeground]), else [showNotice] asks for a
/// tap (Android forbids starting the clock from the background).
Future<bool> handleNativeAlarmPush(
  Map<String, dynamic> data, {
  required bool inForeground,
  required Future<void> Function(AlarmRequest request) showNotice,
  bool enabled = kNativeAlarmEnabled,
  Future<bool> Function(AlarmRequest request) setter = setNativeAlarm,
}) async {
  if (!enabled) return false;
  final request = parseNativeAlarm(data);
  if (request == null) return false;
  // A 4.7 suggestion is never set unasked: it waits for a tap.
  if (inForeground && data['suggest'] != '1') {
    if (await setter(request)) return true;
  }
  await showNotice(request);
  return true;
}

/// One countdown timer to set on the phone's clock app (ZAD_PLAN 8.4).
@immutable
class NativeTimerRequest {
  /// Creates a countdown timer request.
  const new({required this.durationSeconds, this.label = ''});

  /// Parses a push payload into a [NativeTimerRequest], or null if invalid.
  static NativeTimerRequest? tryParse(Map<String, dynamic> data) =>
      parseNativeTimerPayload(data);

  /// Duration in seconds (`1..86400`).
  final int durationSeconds;

  /// Optional label shown on the timer.
  final String label;

  /// «زاد هيرن بعد …».
  String ringText(ZadL10n l10n) => l10n.alarmNoticeZadRings(
    _inDigitsOf(
      l10n,
      _clock(DateTime.now().add(Duration(seconds: durationSeconds))),
    ),
  );

  static String _clock(DateTime t) =>
      '${t.hour}:${t.minute.toString().padLeft(2, '0')}';

  /// Notification body for a closed app with a formatted countdown duration.
  String noticeText(ZadL10n l10n) {
    final hours = durationSeconds ~/ 3600;
    final mins = (durationSeconds % 3600) ~/ 60;
    final secs = durationSeconds % 60;
    final raw = hours > 0
        ? '$hours:${mins.toString().padLeft(2, '0')}:'
              '${secs.toString().padLeft(2, '0')}'
        : '$mins:${secs.toString().padLeft(2, '0')}';
    return l10n.alarmNoticeBody(_inDigitsOf(l10n, raw));
  }

  /// A payload for a notification tap. [ringsAt] is when Zad's own ring is due.
  String toPayload({DateTime? ringsAt}) {
    final json = jsonEncode(<String, Object>{
      'durationSeconds': durationSeconds,
      'label': label,
      'ringsAt': ?ringsAt?.millisecondsSinceEpoch,
    });
    return '$kNativeTimerPayloadPrefix$json';
  }

  @override
  bool operator ==(Object other) =>
      other is NativeTimerRequest &&
      other.durationSeconds == durationSeconds &&
      other.label == label;

  @override
  int get hashCode => Object.hash(durationSeconds, label);
}

/// Reads a push payload into a [NativeTimerRequest]; null when invalid
/// (wrong action, missing or non-integer duration, or outside `1..86400`).
NativeTimerRequest? parseNativeTimerPayload(Map<String, dynamic> data) {
  if (data['action'] != kSetNativeTimerAction) return null;
  final seconds = _intOf(data['durationSeconds'] ?? data['seconds']);
  if (seconds == null ||
      seconds < kMinNativeTimerSeconds ||
      seconds > kMaxNativeTimerSeconds) {
    return null;
  }
  var label = (data['label']?.toString() ?? '').trim();
  if (label.length > _kMaxLabelLength) {
    label = label.substring(0, _kMaxLabelLength);
  }
  return NativeTimerRequest(durationSeconds: seconds, label: label);
}

/// The timer request inside a notification payload, or null when not one.
NativeTimerRequest? timerFromPayload(String? payload) {
  if (payload == null || !payload.startsWith(kNativeTimerPayloadPrefix)) {
    return null;
  }
  try {
    final m = jsonDecode(payload.substring(kNativeTimerPayloadPrefix.length));
    if (m is! Map) return null;
    final seconds = m['durationSeconds'];
    if (seconds is! int ||
        seconds < kMinNativeTimerSeconds ||
        seconds > kMaxNativeTimerSeconds) {
      return null;
    }
    return NativeTimerRequest(
      durationSeconds: seconds,
      label: m['label']?.toString() ?? '',
    );
  } on Object {
    return null;
  }
}

/// The ring a pending countdown's [payload] stands for, or null once it is due
/// or when the payload does not say.
AlarmRing? timerRingFromPayload(String? payload, {required DateTime now}) {
  final request = timerFromPayload(payload);
  if (request == null) return null;
  final m = jsonDecode(payload!.substring(kNativeTimerPayloadPrefix.length));
  final ms = (m as Map)['ringsAt'];
  if (ms is! int || ms <= now.millisecondsSinceEpoch) return null;
  return (
    id: timerRingId(request),
    at: tz.TZDateTime.fromMillisecondsSinceEpoch(tz.UTC, ms),
    weekly: false,
  );
}

/// Starts a native countdown timer on Android via `zad/alarm`; returns false
/// off Android, on out-of-range durations, or when no clock app handles it.
/// Never throws.
Future<bool> setNativeTimer(NativeTimerRequest request) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
  if (request.durationSeconds < kMinNativeTimerSeconds ||
      request.durationSeconds > kMaxNativeTimerSeconds) {
    return false;
  }
  try {
    return await _channel.invokeMethod<bool>('setTimer', <String, Object>{
          'durationSeconds': request.durationSeconds,
          'label': request.label,
        }) ??
        false;
  } on Object {
    return false;
  }
}

/// Handles a push as a countdown timer ask. False when it is not one or the
/// flag is off. True when consumed: set directly when [inForeground], else
/// [showNotice] asks for a tap.
Future<bool> handleNativeTimerPush(
  Map<String, dynamic> data, {
  required bool inForeground,
  required Future<void> Function(NativeTimerRequest request) showNotice,
  bool enabled = kNativeAlarmEnabled,
  Future<bool> Function(NativeTimerRequest request) setter = setNativeTimer,
}) async {
  if (!enabled) return false;
  final request = parseNativeTimerPayload(data);
  if (request == null) return false;
  if (inForeground && data['suggest'] != '1') {
    if (await setter(request)) return true;
  }
  await showNotice(request);
  return true;
}
