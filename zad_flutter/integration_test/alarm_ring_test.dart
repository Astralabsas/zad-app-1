// The real alarm really rings: scheduled a few seconds ahead through the same
// call as «جرّب المنبّه», then waited for in the notification shade. Run by
// .github/scripts/alarm_check.sh. Cloud only (emulator-visual-check.yml).

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:integration_test/integration_test.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/app_language.dart';
import 'package:zad/shared/alerts/application/local_reminders.dart';
import 'package:zad/shared/alerts/data/alert_prefs.dart';
import 'package:zad/shared/alerts/data/push_platform.dart';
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
    final channelId = alarmChannel(
      container.read(alertPrefsProvider),
      container.read(zadL10nProvider),
    ).id;
    Future<bool> ringing() async => (await android.getActiveNotifications())
        .any((n) => n.id == id && n.channelId == channelId);
    expect(await ringing(), isFalse, reason: 'it rang before its time');
    _line('scheduled', channelId);

    // Real time: the alarm is Android's, not the test clock's.
    final waited = Stopwatch()..start();
    var rang = false;
    while (!rang && waited.elapsed < const Duration(seconds: 90)) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
      rang = await ringing();
    }
    _line(rang ? 'ringing' : 'silent', '${waited.elapsed.inSeconds}s');
    expect(rang, isTrue, reason: 'the alarm never fired');

    // What makes it an alarm and not a chime: the alarm stream, at the top.
    final channel = (await android.getNotificationChannels())!.singleWhere(
      (c) => c.id == channelId,
    );
    expect(channel.audioAttributesUsage, AudioAttributesUsage.alarm);
    expect(channel.importance, Importance.max);

    // Still there a moment later: it rings on until answered.
    await Future<void>.delayed(const Duration(seconds: 5));
    expect(await ringing(), isTrue);
  });
}
