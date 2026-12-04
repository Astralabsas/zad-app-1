/// The phone's own notifications for بند ٥٠. No network, no model.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/alerts/data/push_platform.dart';
import 'package:zad/shared/alerts/domain/push_alert.dart';
import 'package:zad/shared/glucose/domain/glucose.dart';

const String _alertChannel = 'zad_glucose_alerts';
const int _dangerId = 0x7A000100;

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
