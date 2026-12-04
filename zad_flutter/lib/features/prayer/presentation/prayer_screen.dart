/// «الصلاة ورمضان» (item 48): today's times, the customer's corrections, the
/// iftar, suhoor and water reminders, and the cards of a fast.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:timezone/timezone.dart' as tz;
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/prayer/presentation/ramadan_cards.dart';
import 'package:zad/shared/alerts/application/local_reminders.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/nearby/domain/nearby.dart';
import 'package:zad/shared/prayer/data/prayer_store.dart';
import 'package:zad/shared/prayer/domain/prayer_day.dart';

/// Opens the screen.
Future<void> showPrayerScreen(BuildContext context) => Navigator.of(context)
    .push<void>(MaterialPageRoute<void>(builder: (_) => const PrayerScreen()));

/// Today's times and the choices under them.
class PrayerScreen extends ConsumerStatefulWidget {
  /// Creates the screen.
  const new({super.key});

  @override
  ConsumerState<PrayerScreen> createState() => _PrayerScreenState();
}

class _PrayerScreenState extends ConsumerState<PrayerScreen> {
  late PrayerSettings _settings = ref.read(prayerStoreProvider).settings();
  late ({GeoPoint at, bool fromPhone}) _point = ref
      .read(prayerStoreProvider)
      .savedPoint();

  @override
  void initState() {
    super.initState();
    unawaited(_locate());
  }

  Future<void> _locate() async {
    final point = await ref.read(prayerStoreProvider).point();
    if (!mounted) return;
    setState(() => _point = point);
    await _resync();
  }

  Future<void> _change(PrayerSettings next) async {
    setState(() => _settings = next);
    await ref.read(prayerStoreProvider).save(next);
    await _resync();
  }

  Future<void> _resync() async {
    try {
      await ref.read(localRemindersProvider).syncPrayer();
    } on Object catch (e) {
      debugPrint('prayer reminders failed: $e');
    }
  }

  Future<void> _nudge(PrayerSlot slot, int by) {
    final value = ((_settings.offsets[slot] ?? 0) + by).clamp(
      -PrayerSettings.maxOffset,
      PrayerSettings.maxOffset,
    );
    return _change(
      _settings.copyWith(
        offsets: <PrayerSlot, int>{..._settings.offsets, slot: value},
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final zone = tz.getLocation(ref.watch(accountTimeZoneProvider));
    final today = tz.TZDateTime.now(zone);
    final country = ref.watch(accountCountryProvider);
    Map<PrayerSlot, DateTime> timesOf(DateTime day) => prayerDay(
      day: day,
      at: _point.at,
      country: country,
      settings: _settings,
    );
    final times = timesOf(today);
    tz.TZDateTime local(DateTime t) => tz.TZDateTime.from(t, zone);
    // The suhoor ahead: this morning's before Fajr, else tomorrow's.
    final nextFajr = local(
      today.isBefore(times[PrayerSlot.fajr]!)
          ? times[PrayerSlot.fajr]!
          : timesOf(
              DateTime(today.year, today.month, today.day + 1),
            )[PrayerSlot.fajr]!,
    );
    final fasting = _settings.fastingOn(today);
    final clock = DateFormat.jm(Localizations.localeOf(context).toString());
    final names = <PrayerSlot, String>{
      PrayerSlot.fajr: l.prayerFajr,
      PrayerSlot.sunrise: l.prayerSunrise,
      PrayerSlot.dhuhr: l.prayerDhuhr,
      PrayerSlot.asr: l.prayerAsr,
      PrayerSlot.maghrib: l.prayerMaghrib,
      PrayerSlot.isha: l.prayerIsha,
    };

    return Scaffold(
      appBar: AppBar(title: Text(l.prayerTitle)),
      body: ListView(
        padding: const EdgeInsets.all(ZadSpacing.gutter),
        children: <Widget>[
          Card(
            child: Column(
              children: <Widget>[
                for (final slot in PrayerSlot.values)
                  ListTile(
                    title: Text(names[slot]!),
                    subtitle: Text(
                      clock.format(tz.TZDateTime.from(times[slot]!, zone)),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      textDirection: TextDirection.ltr,
                      children: <Widget>[
                        IconButton(
                          icon: const Icon(Icons.remove),
                          tooltip: '-1',
                          onPressed: () => unawaited(_nudge(slot, -1)),
                        ),
                        Text(
                          '${_settings.offsets[slot] ?? 0}',
                          textDirection: TextDirection.ltr,
                        ),
                        IconButton(
                          icon: const Icon(Icons.add),
                          tooltip: '+1',
                          onPressed: () => unawaited(_nudge(slot, 1)),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: ZadSpacing.sm),
          Text(_point.fromPhone ? l.prayerFromPhone : l.prayerFromCapital),
          Text(l.prayerCheck),
          const SizedBox(height: ZadSpacing.md),
          SwitchListTile(
            title: Text(l.prayerIftarAlert),
            value: _settings.iftarAlert,
            onChanged: (v) =>
                unawaited(_change(_settings.copyWith(iftarAlert: v))),
          ),
          SwitchListTile(
            title: Text(l.prayerSuhoorAlert),
            value: _settings.suhoorAlert,
            onChanged: (v) =>
                unawaited(_change(_settings.copyWith(suhoorAlert: v))),
          ),
          SwitchListTile(
            title: Text(l.rmFasting),
            value: _settings.fasting,
            onChanged: (v) =>
                unawaited(_change(_settings.copyWith(fasting: v))),
          ),
          SwitchListTile(
            title: Text(l.rmWaterAlert),
            subtitle: Text(l.rmWaterHint),
            value: _settings.waterAlert,
            onChanged: (v) =>
                unawaited(_change(_settings.copyWith(waterAlert: v))),
          ),
          SwitchListTile(
            title: Text(l.prayerHanafi),
            value: _settings.hanafiAsr,
            onChanged: (v) =>
                unawaited(_change(_settings.copyWith(hanafiAsr: v))),
          ),
          if (fasting) ...<Widget>[
            FastingDoseCard(
              fajr: local(times[PrayerSlot.fajr]!),
              maghrib: local(times[PrayerSlot.maghrib]!),
            ),
            SuhoorCards(key: ValueKey<DateTime>(nextFajr), fajr: nextFajr),
          ],
          const ThirstCard(),
        ],
      ),
    );
  }
}
