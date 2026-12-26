// What is said over a dose alarm, and when nothing is.

import 'dart:typed_data';
import 'dart:ui' show Locale;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/app_language.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/shared/alerts/application/local_reminders.dart';
import 'package:zad/shared/alerts/data/alert_prefs.dart';
import 'package:zad/shared/alerts/data/spoken_alerts.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/pharmacy/domain/medicine.dart';
import 'package:zad/shared/prayer/data/suhoor_repository.dart';

class _Speaker extends Fake implements SpokenAlerts {
  final List<List<SpokenAlert>> said = <List<SpokenAlert>>[];
  int cleared = 0;

  @override
  Future<void> replace(String group, List<SpokenAlert> alerts) async =>
      said.add(alerts);

  @override
  Future<void> clear() async => cleared++;
}

class _Sleep extends Fake implements SuhoorRepository {
  ({int bed, int wake})? window;
  bool offline = false;

  @override
  Future<({int bed, int wake})?> sleepWindow() async {
    if (offline) throw Exception('offline');
    return window;
  }
}

Medicine _medicine(String times, {String? person}) => Medicine(
  id: 'm1',
  userId: 'u1',
  name: 'Panadol',
  doseTimesRaw: times,
  forPerson: person,
);

void main() {
  late _Speaker speaker;
  late _Sleep sleep;
  late Box<String> box;
  late ProviderContainer container;
  late LocalReminders reminders;

  setUp(() async {
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    box = await Hive.openBox<String>('speech', bytes: Uint8List(0));
    speaker = _Speaker();
    sleep = _Sleep();
    container = ProviderContainer(
      overrides: [
        spokenAlertsProvider.overrideWithValue(speaker),
        suhoorRepositoryProvider.overrideWithValue(sleep),
        alertPrefsProvider.overrideWithValue(AlertPrefs(box)),
        accountTimeZoneProvider.overrideWithValue('Africa/Cairo'),
        zadL10nProvider.overrideWithValue(lookupZadL10n(const Locale('ar'))),
        localStoreProvider.overrideWithValue(
          ZadLocalStore(
            outbox: box,
            transactions: box,
            documents: box,
            chat: box,
            inventory: box,
            shopping: box,
            pharmacy: box,
            subscriptions: box,
            device: box,
          ),
        ),
      ],
    );
    reminders = container.read(localRemindersProvider);
  });

  tearDown(() async {
    container.dispose();
    await box.close();
  });

  Future<List<SpokenAlert>> sync([String times = '14:00']) async {
    // Zad's own tone carries the words itself; a picked one needs them said.
    AlertPrefs(box).setNotificationSoundUri('content://tone');
    await reminders.syncDoseSpeech(<Medicine>[_medicine(times)]);
    return speaker.said.last;
  }

  test('the name is not said unless chosen', () async {
    final alert = (await sync()).single;
    expect(alert.text, 'معاد الدوا جه دلوقتي. بالشفا إن شاء الله.');
    expect(alert.clip, 'zad_voice_medicine_eg');
    expect((alert.hour, alert.minute), (14, 0));
    expect(alert.zone, 'Africa/Cairo');
    expect(alert.language, 'ar');
    expect(alert.watch, hasLength(1));
  });

  test('with the name on, it is said', () async {
    AlertPrefs(box).setEnabled(AlertPrefs.sayMedicineName, enabled: true);
    final alert = (await sync()).single;
    expect(alert.text, 'معاد دوا Panadol');
    // A recording cannot hold the name.
    expect(alert.clip, isNull);
  });

  test('a Gulf account hears the Saudi clip and the same words', () {
    final said = doseSpeech(
      <Medicine>[_medicine('14:00')],
      l10n: lookupZadL10n(const Locale('ar')),
      zone: 'Asia/Kuwait',
      bed: 23 * 60,
      wake: 7 * 60,
      sayName: false,
      country: 'KW',
    ).single;
    expect(said.clip, 'zad_voice_medicine_sa');
    expect(said.text, 'حان وقت الدواء. بالشفاء إن شاء الله.');
    expect(said.language, 'ar_SA');
  });

  test('the clip follows the app language', () {
    expect(speechClipLanguage('en', 'SA'), 'en');
    expect(speechClipLanguage('tr', null), 'tr');
    expect(speechClipLanguage('ar_SA', 'EG'), 'sa');
    expect(speechClipLanguage('ar', null), 'eg');
  });

  test('switch off: nothing is left to say', () async {
    AlertPrefs(box).setEnabled(AlertPrefs.voiceSpokenAlerts, enabled: false);
    expect(await sync(), isEmpty);
  });

  test('quiet hours: 23 to 7 until the household says otherwise', () async {
    final said = await sync('06:59,07:00,22:59,23:00');
    expect(said.map((a) => (a.hour, a.minute)), <(int, int)>[(7, 0), (22, 59)]);
  });

  test('the sleep window wins, and stays when offline', () async {
    sleep.window = (bed: 13 * 60, wake: 15 * 60);
    expect(await sync('06:00,14:00'), hasLength(1));
    expect(speaker.said.last.single.hour, 6);

    sleep.offline = true;
    expect((await sync('06:00,14:00')).single.hour, 6);
  });

  test('two medicines at one time are one sentence', () {
    final said = doseSpeech(
      <Medicine>[
        _medicine('14:00'),
        const Medicine(
          id: 'm2',
          userId: 'u1',
          name: 'Zyrtec',
          doseTimesRaw: '14:00',
          forPerson: 'ماما',
        ),
      ],
      l10n: lookupZadL10n(const Locale('ar')),
      zone: 'Africa/Cairo',
      bed: 23 * 60,
      wake: 7 * 60,
      sayName: false,
    );
    expect(said.single.text, 'معاد الدوا جه دلوقتي. بالشفا إن شاء الله.');
    expect(said.single.watch, hasLength(2));
  });

  test('signing out forgets the sentences', () async {
    await reminders.cancelAll().catchError((Object _) {});
    expect(speaker.cleared, 1);
  });
}
