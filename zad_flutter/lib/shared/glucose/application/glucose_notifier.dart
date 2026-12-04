/// The phone's own notifications for بند ٥٠. No network, no model.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/alerts/data/push_platform.dart';
import 'package:zad/shared/alerts/domain/push_alert.dart';
import 'package:zad/shared/glucose/domain/glucose.dart';
import 'package:zad/shared/glucose/domain/glucose_patterns.dart';

const String _alertChannel = 'zad_glucose_alerts';
const int _dangerId = 0x7A000100;
const String _checkChannel = 'zad_glucose_checks';
const int _mealCheckId = 0x7A000101;
// Four at most: HbA1c twice and the appointment twice.
const int _careBaseId = 0x7A000110;

/// The danger alert's words: the number with its unit, then the doctor's
/// instructions exactly as the patient wrote them.
({String title, String body}) dangerAlertText(
  GlucoseReading reading,
  GlucoseSettings settings,
  ZadL10n l,
) {
  final instructions = settings.doctorInstructions;
  return (
    title: l.glDangerTitle(reading.shown),
    body: instructions == null
        ? l.glMeasureAgainHint
        : '${l.glDoctorSays}\n$instructions',
  );
}

/// Shows and schedules them.
class GlucoseNotifier {
  /// Creates it.
  const new();

  NotificationDetails _details(String channel, String name, String body) =>
      NotificationDetails(
        android: AndroidNotificationDetails(
          channel,
          name,
          importance: Importance.max,
          priority: Priority.max,
          icon: 'ic_stat_zad',
          styleInformation: BigTextStyleInformation(body),
        ),
      );

  /// The one pending «أكلت؟»: at [at], or none when [at] is null or long
  /// past. A question — a meal not logged is not a meal not eaten.
  Future<void> mealCheck(DateTime? at, DateTime now, ZadL10n l) async {
    try {
      await zadLocalNotifications.cancel(id: _mealCheckId);
      if (at == null || now.difference(at) > const Duration(hours: 2)) return;
      final soonest = now.add(const Duration(minutes: 1));
      await _schedule(
        _mealCheckId,
        at.isBefore(soonest) ? soonest : at,
        l.glAteQuestion,
        l.glAteQuestionBody,
        l.glChannelChecks,
      );
    } on Object catch (e) {
      debugPrint('glucose meal check failed: $e');
    }
  }

  /// The HbA1c and appointment reminders: the old ones gone, [reminders] in
  /// their place. They ring from the phone, with no network.
  Future<void> care(List<CareReminder> reminders, ZadL10n l) async {
    try {
      for (var i = 0; i < 4; i++) {
        await zadLocalNotifications.cancel(id: _careBaseId + i);
      }
      for (var i = 0; i < reminders.length && i < 4; i++) {
        final r = reminders[i];
        final day = '${r.due.day}/${r.due.month}';
        await _schedule(
          _careBaseId + i,
          r.at,
          r.kind == CareKind.hba1c ? l.glHba1cReminder : l.glCheckupReminder,
          l.glCareReminderBody(day),
          l.glChannelChecks,
        );
      }
    } on Object catch (e) {
      debugPrint('glucose care reminders failed: $e');
    }
  }

  Future<void> _schedule(
    int id,
    DateTime at,
    String title,
    String body,
    String channelName,
  ) async {
    final exact =
        await zadLocalNotifications
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.canScheduleExactNotifications() ??
        false;
    await zadLocalNotifications.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: tz.TZDateTime.from(at.toUtc(), tz.UTC),
      notificationDetails: _details(_checkChannel, channelName, body),
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      payload: payloadFor(AlertDestination.glucose),
    );
  }

  /// Right away.
  Future<void> danger(
    GlucoseReading reading,
    GlucoseSettings settings,
    ZadL10n l,
  ) async {
    final text = dangerAlertText(reading, settings, l);
    try {
      await zadLocalNotifications.show(
        id: _dangerId,
        title: text.title,
        body: text.body,
        notificationDetails: _details(
          _alertChannel,
          l.glChannelAlerts,
          text.body,
        ),
        payload: payloadFor(AlertDestination.glucose),
      );
    } on Object catch (e) {
      // The screen shows the same alert; a missing plugin must not lose
      // the reading.
      debugPrint('glucose danger notification failed: $e');
    }
  }
}

/// The notifier.
final glucoseNotifierProvider = Provider<GlucoseNotifier>(
  (ref) => const GlucoseNotifier(),
);
