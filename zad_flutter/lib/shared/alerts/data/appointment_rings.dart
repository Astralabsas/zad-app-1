/// The phone's side of Zad's ringing alarm: its channel, its notification, and
/// the two answers. Everything here also runs in a background isolate (a push
/// with the app closed, «أجّل» from the shade), so it takes no providers.
library;

import 'dart:async';
import 'dart:ui' show DartPluginRegistrant;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/alerts/domain/appointment_ring.dart';

const String _channelId = 'zad_appointment_alarm';

const MethodChannel _native = MethodChannel('zad/ring');

AndroidFlutterLocalNotificationsPlugin? _androidOf(
  FlutterLocalNotificationsPlugin plugin,
) => plugin
    .resolvePlatformSpecificImplementation<
      AndroidFlutterLocalNotificationsPlugin
    >();

/// Creates the alarm's channel. It rings on the alarm volume, so a phone with
/// its notifications muted still rings. The channel exists only while the
/// alarm is on: the background isolate reads the switch from it.
Future<void> createRingChannel(
  FlutterLocalNotificationsPlugin plugin,
  ZadL10n l,
) async => await _androidOf(plugin)?.createNotificationChannel(
  AndroidNotificationChannel(
    _channelId,
    l.ringChannel,
    importance: Importance.max,
    sound: const UriAndroidNotificationSound(
      'content://settings/system/alarm_alert',
    ),
    audioAttributesUsage: AudioAttributesUsage.alarm,
  ),
);

/// Turns the alarm off on this phone: every ring cancelled, the channel gone.
Future<void> removeRings(FlutterLocalNotificationsPlugin plugin) async {
  for (final p in await pendingRings(plugin)) {
    await plugin.cancel(id: p.id);
  }
  await _androidOf(plugin)?.deleteNotificationChannel(channelId: _channelId);
}

/// The rings scheduled on this phone, snoozed ones included.
Future<List<({int id, RingNotice notice})>> pendingRings(
  FlutterLocalNotificationsPlugin plugin,
) async => <({int id, RingNotice notice})>[
  for (final p in await plugin.pendingNotificationRequests())
    if (RingNotice.fromPayload(p.payload) case final notice?)
      (id: p.id, notice: notice),
];

/// The words of [a]'s ring at [at] (the appointment's own time is
/// `remind` minutes later).
RingNotice ringNoticeFor(RingAppointment a, tz.TZDateTime at, ZadL10n l) {
  final who = a.forPerson?.trim() ?? '';
  final start = at.add(Duration(minutes: a.remindMinutesBefore));
  // Western digits, as every other screen.
  final clock = DateFormat.jm(l.localeName)
      .format(
        DateTime(start.year, start.month, start.day, start.hour, start.minute),
      )
      .replaceAllMapped(
        RegExp('[\u0660-\u0669]'),
        (m) => '${m[0]!.codeUnitAt(0) - 0x0660}',
      );
  return RingNotice(
    id: a.id,
    title: who.isEmpty ? a.title : '$who: ${a.title}',
    body: l.ringBody(clock),
    done: l.ringDone,
    snooze: l.ringSnooze,
  );
}

NotificationDetails _details(RingNotice n, String channelName) =>
    NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        channelName,
        importance: Importance.max,
        priority: Priority.max,
        icon: 'ic_stat_zad',
        category: AndroidNotificationCategory.alarm,
        audioAttributesUsage: AudioAttributesUsage.alarm,
        fullScreenIntent: true,
        ongoing: true,
        autoCancel: false,
        timeoutAfter: kRingTimeout.inMilliseconds,
        // FLAG_INSISTENT: the sound repeats until it is answered.
        additionalFlags: Int32List.fromList(const <int>[4]),
        actions: <AndroidNotificationAction>[
          AndroidNotificationAction(kRingDoneActionId, n.done),
          AndroidNotificationAction(kRingSnoozeActionId, n.snooze),
        ],
      ),
    );

Future<void> _schedule(
  FlutterLocalNotificationsPlugin plugin,
  RingNotice n, {
  required int id,
  required tz.TZDateTime at,
  DateTimeComponents? repeat,
}) async {
  final exact =
      await _androidOf(plugin)?.canScheduleExactNotifications() ?? false;
  await plugin.zonedSchedule(
    id: id,
    title: n.title,
    body: n.body,
    scheduledDate: at,
    notificationDetails: _details(n, n.title),
    androidScheduleMode: exact
        ? AndroidScheduleMode.alarmClock
        : AndroidScheduleMode.inexactAllowWhileIdle,
    matchDateTimeComponents: repeat,
    payload: n.toPayload(),
  );
}

/// Schedules [a]'s next ring; false when it has none, and then whatever was
/// scheduled for it is cancelled.
Future<bool> scheduleRing(
  FlutterLocalNotificationsPlugin plugin,
  RingAppointment a,
  tz.TZDateTime now,
  ZadL10n l,
) async {
  final next = nextRing(a, now);
  if (next == null) return false;
  final notice = ringNoticeFor(a, next.at, l);
  await _schedule(
    plugin,
    notice,
    id: notice.notificationId,
    at: next.at,
    repeat: next.repeat,
  );
  return true;
}

/// Rings [notice] again in ten minutes.
Future<void> snoozeRing(
  FlutterLocalNotificationsPlugin plugin,
  RingNotice notice,
) => _schedule(
  plugin,
  notice,
  id: notice.snoozeId,
  at: tz.TZDateTime.now(tz.UTC).add(kRingSnooze),
);

/// «تمام» and «أجّل ١٠ دقايق» from the shade or the locked screen. Android
/// runs it in an isolate of its own and has already stopped the ring.
@pragma('vm:entry-point')
Future<void> ringBackgroundResponse(NotificationResponse response) async {
  if (response.actionId != kRingSnoozeActionId) return;
  final notice = RingNotice.fromPayload(response.payload);
  if (notice == null) return;
  DartPluginRegistrant.ensureInitialized();
  await snoozeRing(FlutterLocalNotificationsPlugin(), notice);
}

/// An appointment made, moved or cancelled away from this phone (Telegram,
/// another device). True when [data] was one. Nothing is scheduled on a phone
/// whose alarm is off.
Future<bool> handleRingPush(Map<String, dynamic> data) async {
  if (data['action'] != kRingPushAction) return false;
  final push = ringFromPush(data);
  if (push == null) return true;
  final plugin = FlutterLocalNotificationsPlugin();
  final a = push.appointment;
  final on =
      (await _androidOf(plugin)?.getNotificationChannels() ??
              const <AndroidNotificationChannel>[])
          .any((c) => c.id == _channelId);
  if (!on) return true;
  var kept = false;
  if (!push.cancelled) {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
    var zone = tz.UTC;
    try {
      zone = tz.getLocation('${data['time_zone']}');
    } on Object {
      // An unknown zone moves only how a repeat crosses a clock change.
    }
    kept = await scheduleRing(
      plugin,
      a,
      tz.TZDateTime.now(zone),
      zadL10nArabic,
    );
  }
  for (final p in await pendingRings(plugin)) {
    if (p.notice.id != a.id) continue;
    // Moved or cancelled: a snooze of the old time goes too.
    if (!kept || p.id == p.notice.snoozeId) await plugin.cancel(id: p.id);
  }
  return true;
}

/// The ring on screen now; null when there is none.
class RingController extends Notifier<RingNotice?> {
  @override
  RingNotice? build() => null;

  /// The app was opened by a ring.
  void show(RingNotice notice) => state = notice;

  /// Opened by a ring while it was not running.
  Future<void> showLaunch() async {
    try {
      final launch = await FlutterLocalNotificationsPlugin()
          .getNotificationAppLaunchDetails();
      if (!(launch?.didNotificationLaunchApp ?? false)) return;
      final notice = RingNotice.fromPayload(
        launch?.notificationResponse?.payload,
      );
      if (notice != null && ref.mounted) state = notice;
    } on Object catch (e) {
      debugPrint('ring launch not read: $e');
    }
  }

  /// The ring's screen is drawn: the cover over the app may go.
  Future<void> shown() => _call('shown');

  /// «تمام», or «أجّل» with [snooze].
  Future<void> answer({required bool snooze}) async {
    final notice = state;
    if (notice == null) return;
    try {
      if (snooze) await snoozeRing(FlutterLocalNotificationsPlugin(), notice);
    } on Object catch (e) {
      debugPrint('ring not snoozed: $e');
    }
    // Only what is on screen: cancelling through the plugin would also cancel
    // the rest of a daily appointment.
    await _call('dismiss', <int>[notice.notificationId, notice.snoozeId]);
    state = null;
  }

  Future<void> _call(String method, [Object? args]) async {
    try {
      await _native.invokeMethod<void>(method, args);
    } on Object catch (e) {
      debugPrint('ring $method: $e');
    }
  }
}

/// The ring on screen now.
final ringProvider = NotifierProvider<RingController, RingNotice?>(
  RingController.new,
);
