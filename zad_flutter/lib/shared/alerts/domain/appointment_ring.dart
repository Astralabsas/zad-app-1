/// Zad's own ringing alarm for an appointment (owner, 2026-12-19): «نبهني على
/// معاد كذا» rings the phone instead of only leaving a message.
///
/// Pure: when each appointment rings, and what its notification carries. The
/// payload holds its own words, so the background isolate can snooze without
/// the app's language or the session.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart'
    show DateTimeComponents;
import 'package:timezone/timezone.dart' as tz;

/// «تمام».
const String kRingDoneActionId = 'zad_ring_done';

/// «أجّل ١٠ دقايق».
const String kRingSnoozeActionId = 'zad_ring_snooze';

/// The push that tells a closed phone about an appointment.
const String kRingPushAction = 'APPOINTMENT_RING';

/// Prefix of a ring's notification payload; `MainActivity` reads it too.
const String kRingPayloadPrefix = 'ring:';

/// How long a snooze waits.
const Duration kRingSnooze = Duration(minutes: 10);

/// How long one ring lasts before it gives up.
const Duration kRingTimeout = Duration(minutes: 5);

/// An upcoming appointment, as the alarm needs it.
typedef RingAppointment = ({
  String id,
  String title,
  DateTime startsAt,
  int remindMinutesBefore,
  String recurrence,
  String? forPerson,
});

/// When [a] next rings after [now], in [now]'s zone, and how it repeats; null
/// when it does not ring: its time has passed, or it is hourly (a glass of
/// water every hour is a nudge, not an alarm).
({tz.TZDateTime at, DateTimeComponents? repeat})? nextRing(
  RingAppointment a,
  tz.TZDateTime now,
) {
  final zone = now.location;
  final start = tz.TZDateTime.from(
    a.startsAt,
    zone,
  ).subtract(Duration(minutes: a.remindMinutesBefore));
  // Civil arithmetic: 7:00 stays 7:00 across a clock change.
  tz.TZDateTime on(int month, int day) =>
      tz.TZDateTime(zone, start.year, month, day, start.hour, start.minute);
  switch (a.recurrence) {
    case 'once':
      return start.isAfter(now) ? (at: start, repeat: null) : null;
    case 'daily' || 'weekly':
      final step = a.recurrence == 'daily' ? 1 : 7;
      var day = start.day;
      if (!start.isAfter(now)) {
        day += now.difference(start).inDays ~/ step * step;
        while (!on(start.month, day).isAfter(now)) {
          day += step;
        }
      }
      return (
        at: on(start.month, day),
        repeat: step == 1
            ? DateTimeComponents.time
            : DateTimeComponents.dayOfWeekAndTime,
      );
    case 'monthly':
      // The day a month lacks (31) is skipped, not moved to the next month.
      for (var m = start.month; ; m++) {
        final at = on(m, start.day);
        if (at.day == start.day && at.isAfter(now)) {
          return (
            at: at,
            repeat: start.day <= 28
                ? DateTimeComponents.dayOfMonthAndTime
                : null,
          );
        }
      }
    default:
      return null;
  }
}

/// What a ring says and does.
@immutable
class RingNotice {
  /// Creates a notice.
  const new({
    required this.id,
    required this.title,
    required this.body,
    required this.done,
    required this.snooze,
  });

  /// Reads a payload; null when it is not a ring's.
  static RingNotice? fromPayload(String? payload) {
    if (payload == null || !payload.startsWith(kRingPayloadPrefix)) return null;
    try {
      final m = jsonDecode(payload.substring(kRingPayloadPrefix.length)) as Map;
      return RingNotice(
        id: m['id'] as String,
        title: m['title'] as String,
        body: m['body'] as String,
        done: m['done'] as String,
        snooze: m['snooze'] as String,
      );
    } on Object {
      return null;
    }
  }

  /// The appointment.
  final String id;

  /// «معاد الدكتور», starting with whose it is when not the customer's own.
  final String title;

  /// Its time.
  final String body;

  /// The «تمام» button.
  final String done;

  /// The «أجّل ١٠ دقايق» button.
  final String snooze;

  /// The notification's payload.
  String toPayload() =>
      kRingPayloadPrefix +
      jsonEncode(<String, String>{
        'id': id,
        'title': title,
        'body': body,
        'done': done,
        'snooze': snooze,
      });

  /// The alarm's notification id: stable across launches, unlike
  /// `String.hashCode`.
  int get notificationId {
    var h = 0x811C9DC5;
    for (final c in utf8.encode('appointment-ring|$id')) {
      h = ((h ^ c) * 0x01000193) & 0x7FFFFFFF;
    }
    return (h & 0x0FFFFFFF) | 0x20000000;
  }

  /// The snooze has its own id: on a daily appointment, the alarm's id is the
  /// whole series.
  int get snoozeId => notificationId | 0x10000000;
}

/// The appointment a [kRingPushAction] push carries. `cancelled` is true when
/// its alarm must go; null when the push is not one.
({RingAppointment appointment, bool cancelled})? ringFromPush(
  Map<String, dynamic> data,
) {
  if (data['action'] != kRingPushAction) return null;
  final id = '${data['id'] ?? ''}'.trim();
  final startsAt = DateTime.tryParse('${data['starts_at']}');
  if (id.isEmpty) return null;
  final cancelled = data['cancelled'] == '1';
  final title = '${data['name'] ?? ''}'.trim();
  if (!cancelled && (startsAt == null || title.isEmpty)) return null;
  final who = '${data['for_person'] ?? ''}'.trim();
  return (
    appointment: (
      id: id,
      title: title,
      startsAt: startsAt ?? DateTime.utc(1970),
      remindMinutesBefore: int.tryParse('${data['remind']}') ?? 0,
      recurrence: '${data['recurrence'] ?? 'once'}',
      forPerson: who.isEmpty ? null : who,
    ),
    cancelled: cancelled,
  );
}
