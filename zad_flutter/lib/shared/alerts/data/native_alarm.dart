/// The phone's own alarm (ZAD_PLAN 1.14).
///
/// zad-brain sends a data-only push `{action: SET_NATIVE_ALARM, hour, minute,
/// label, days}`. With the app open the alarm is set at once; with it closed
/// Android forbids starting the clock from the background, so a notification
/// asks for a tap and the tap sets it. Behind [kNativeAlarmEnabled]: off, the
/// push is ignored exactly as before.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:zad/core/l10n/l10n.dart';

/// `--dart-define=ZAD_NATIVE_ALARM=true` turns the handler on.
const bool kNativeAlarmEnabled = bool.fromEnvironment('ZAD_NATIVE_ALARM');

/// The push's `action` value.
const String kSetNativeAlarmAction = 'SET_NATIVE_ALARM';

/// Prefix of a notification payload that carries an alarm request.
const String kNativeAlarmPayloadPrefix = 'nativeAlarm:';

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
  });

  /// 0-23.
  final int hour;

  /// 0-59.
  final int minute;

  /// The alarm's name.
  final String label;

  /// Calendar day ints, empty for a one-off alarm.
  final List<int> days;

  /// The notification body for a closed app («Tap to set the alarm for 6:00»).
  String noticeText(ZadL10n l10n) {
    const digits = '٠١٢٣٤٥٦٧٨٩'; // l10n: data
    String ar(String s) => s.split('').map((c) => digits[int.parse(c)]).join();
    final time = '${ar('$hour')}:${ar(minute.toString().padLeft(2, '0'))}';
    return l10n.alarmNoticeBody(time);
  }

  /// A payload for a notification tap.
  String toPayload() {
    final json = jsonEncode(<String, Object>{
      'hour': hour,
      'minute': minute,
      'label': label,
      'days': days,
    });
    return '$kNativeAlarmPayloadPrefix$json';
  }

  @override
  bool operator ==(Object other) =>
      other is AlarmRequest &&
      other.hour == hour &&
      other.minute == minute &&
      other.label == label &&
      listEquals(other.days, days);

  @override
  int get hashCode => Object.hash(hour, minute, label, Object.hashAll(days));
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
  return AlarmRequest(hour: hour, minute: minute, label: label, days: days);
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
    );
  } on Object {
    return null;
  }
}

/// Sets the phone's alarm; false when it cannot be (no clock app, not
/// Android, a test host). Never throws. iPhone: no-op until the iPhone app
/// has its own alarm path (iOS parity).
Future<bool> setNativeAlarm(AlarmRequest request) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
  try {
    return await _channel.invokeMethod<bool>('setAlarm', <String, Object>{
          'hour': request.hour,
          'minute': request.minute,
          'label': request.label,
          'days': request.days,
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
