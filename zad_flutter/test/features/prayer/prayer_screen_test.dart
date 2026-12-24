// Item 48 all year: outside Ramadan the page still shows the day's times, the
// next prayer, the countdown to Ramadan and a switch per prayer, and none of
// the fasting cards.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/prayer/presentation/prayer_screen.dart';
import 'package:zad/shared/alerts/application/local_reminders.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/nearby/domain/nearby.dart';
import 'package:zad/shared/prayer/data/prayer_store.dart';
import 'package:zad/shared/prayer/domain/prayer_day.dart';

import '../../support/fonts.dart';

class _Store implements PrayerStore {
  PrayerSettings value = const PrayerSettings();

  @override
  PrayerSettings settings() => value;

  @override
  Future<void> save(PrayerSettings v) async => value = v;

  @override
  ({GeoPoint at, bool fromPhone}) savedPoint() =>
      (at: kMarketCapitals['EG']!, fromPhone: false);

  @override
  Future<({GeoPoint at, bool fromPhone})> point() async => savedPoint();
}

class _Reminders implements LocalReminders {
  @override
  Future<void> syncPrayer() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(() async {
    tz_data.initializeTimeZones();
    await loadZadFonts();
  });

  testWidgets('outside Ramadan: times, next prayer, countdown, alerts', (
    tester,
  ) async {
    // The test runs on any date; skip the Ramadan case rather than fake it.
    final inRamadan = isRamadan(DateTime.now());
    final store = _Store();
    tester.view
      ..physicalSize = const Size(400, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          prayerStoreProvider.overrideWithValue(store),
          localRemindersProvider.overrideWithValue(_Reminders()),
          accountTimeZoneProvider.overrideWithValue('Africa/Cairo'),
          accountCountryProvider.overrideWithValue('EG'),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: const PrayerScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('الفجر (والإمساك)'), findsWidgets);
    expect(find.text('الشروق'), findsOneWidget);
    // The sound switch stands above the prayers, off until chosen.
    final l = lookupZadL10n(const Locale('ar'));
    final sound = find.widgetWithText(SwitchListTile, l.prayerLevelFullTitle);
    expect(tester.widget<SwitchListTile>(sound).value, isFalse);
    expect(
      tester.getTopLeft(sound).dy,
      lessThan(tester.getTopLeft(find.byType(SwitchListTile).at(1)).dy),
    );
    expect(find.text('الصلاة الجاية'), findsOneWidget);
    expect(find.text('باقي على رمضان'), findsOneWidget);
    expect(find.text('نبّهني على كل صلاة'), findsOneWidget);
    if (!inRamadan) {
      expect(
        find.text('نبّهني على السحور (ميعاد البيت، أو قبل الفجر بـ٤٥ دقيقة)'),
        findsNothing,
      );
      expect(find.text('عشان العطش في الصيام'), findsNothing);
    }

    final fajrSwitch = find.widgetWithText(SwitchListTile, 'الفجر (والإمساك)');
    await tester.ensureVisible(fajrSwitch);
    await tester.tap(fajrSwitch);
    await tester.pump();
    expect(store.value.prayerAlerts, <PrayerSlot>{PrayerSlot.fajr});

    await tester.pumpWidget(const SizedBox());
  });
}
