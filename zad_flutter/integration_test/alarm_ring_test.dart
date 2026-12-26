// The real alarm really rings: scheduled a few seconds ahead through the same
// call as «جرّب المنبّه», then waited for in the notification shade. Run by
// .github/scripts/alarm_check.sh, which reads `dumpsys audio` while it rings.
// Also one background `appointment_soon`, on Zad's recorded channel.
// Cloud only (emulator-visual-check.yml).

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:integration_test/integration_test.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/alerts/application/local_reminders.dart';
import 'package:zad/shared/alerts/data/push_platform.dart';
import 'package:zad/shared/alerts/domain/push_alert.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';

void _line(String step, String detail) =>
    debugPrintSynchronously('ZADALARM|$step|$detail');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('an alarm scheduled seconds ahead rings', (tester) async {
    await Hive.initFlutter();
    final store = await ZadLocalStore.open();
    tz_data.initializeTimeZones();
    await zadLocalNotifications.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_zad'),
      ),
    );
    final android = zadLocalNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()!;
    final container = ProviderContainer(
      overrides: [
        localStoreProvider.overrideWithValue(store),
        accountTimeZoneProvider.overrideWithValue('Africa/Cairo'),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(zadLocalNotifications.cancelAll);
    await zadLocalNotifications.cancelAll();

    expect(
      await container.read(localRemindersProvider).ringTest(),
      isTrue,
      reason: 'the phone blocks notifications',
    );
    final pending = await zadLocalNotifications.pendingNotificationRequests();
    expect(pending, hasLength(1), reason: 'nothing was scheduled');
    final id = pending.single.id;
    Future<String?> channelOf() async =>
        (await android.getActiveNotifications())
            .where((n) => n.id == id)
            .firstOrNull
            ?.channelId;
    Future<bool> ringing() async => await channelOf() != null;
    expect(await ringing(), isFalse, reason: 'it rang before its time');
    _line('scheduled', '$id');

    // Real time: the alarm is Android's, not the test clock's.
    final waited = Stopwatch()..start();
    var rang = false;
    while (!rang && waited.elapsed < const Duration(seconds: 90)) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
      rang = await ringing();
    }
    _line(rang ? 'ringing' : 'silent', '${waited.elapsed.inSeconds}s');
    expect(rang, isTrue, reason: 'the alarm never fired');

    // Spoken alerts are on by default: a dose at noon rings with Zad's voice.
    final channelId = (await channelOf())!;
    _line('channel', channelId);
    expect(channelId, startsWith('zad_alarm_medicine_'));

    // What makes it an alarm and not a chime: the alarm stream, at the top.
    final channel = (await android.getNotificationChannels())!.singleWhere(
      (c) => c.id == channelId,
    );
    expect(channel.audioAttributesUsage, AudioAttributesUsage.alarm);
    expect(channel.importance, Importance.max);

    // Still there later: it rings on until answered. Long enough for the script
    // to see the player.
    await Future<void>.delayed(const Duration(seconds: 15));
    expect(await ringing(), isTrue);
    await zadLocalNotifications.cancelAll();

    // The app closed: the push lands on the recorded channel.
    await showAlertInBackground(
      PushAlert.fromMessage(
        data: const <String, dynamic>{
          'title': 't',
          'body': 'b',
          'moment': 'appointment_soon',
        },
      ),
    );
    await Future<void>.delayed(const Duration(seconds: 1));
    final spoken = (await android.getActiveNotifications()).single.channelId;
    _line('appointment', '$spoken');
    expect(spoken, startsWith('zad_voice_appointment_'));
  });
}
