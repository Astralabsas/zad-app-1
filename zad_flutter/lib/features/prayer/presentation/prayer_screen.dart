/// «الصلاة ورمضان» (item 48): every day of the year, the times, the next
/// prayer, the countdown to Ramadan, a reminder per prayer and the customer's
/// corrections. The iftar, suhoor and water choices and the cards of a fast
/// show only in a fast.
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
import 'package:zad/shared/prayer/domain/prayer_schedule.dart';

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

  Timer? _tick;

  @override
  void initState() {
    super.initState();
    unawaited(_locate());
    // The countdowns move by the minute.
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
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
    final next = nextPrayer(
      now: today,
      times: times,
      tomorrowFajr: timesOf(
        DateTime(today.year, today.month, today.day + 1),
      )[PrayerSlot.fajr]!,
    );
    final ramadan = ramadanCountdown(today);
    final soon = ramadan != null && !ramadan.inProgress && ramadan.days < 7;
    String left(Duration d) => d.inHours > 0
        ? l.prayerLeftHM(d.inHours, d.inMinutes % 60)
        : l.prayerLeftM(d.inMinutes < 1 ? 1 : d.inMinutes);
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
            child: ListTile(
              title: Text(l.prayerNextTitle),
              subtitle: Text(
                l.prayerNextIn(
                  names[next.slot]!,
                  left(next.at.difference(today)),
                ),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ),
          if (ramadan != null)
            Card(
              child: ListTile(
                title: Text(l.rmCountdownTitle),
                subtitle: Text(
                  ramadan.inProgress
                      ? l.rmInProgress(ramadan.dayNumber)
                      : l.rmCountdownBody(ramadan.days, ramadan.hours),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ),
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
          Padding(
            padding: const EdgeInsets.symmetric(vertical: ZadSpacing.sm),
            child: Text(
              l.prayerAlertsTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          Text(l.prayerAlertsHint),
          // Above the prayers: it is what makes any of them heard.
          SwitchListTile(
            secondary: Icon(
              _settings.fullLevel
                  ? Icons.volume_up_rounded
                  : Icons.volume_off_rounded,
            ),
            title: Text(l.prayerLevelFullTitle),
            subtitle: Text(l.prayerLevelFullHint),
            value: _settings.fullLevel,
            onChanged: (v) =>
                unawaited(_change(_settings.copyWith(fullLevel: v))),
          ),
          for (final slot in kPrayerAlertSlots)
            SwitchListTile(
              title: Text(names[slot]!),
              value: _settings.prayerAlerts.contains(slot),
              onChanged: (v) => unawaited(
                _change(
                  _settings.copyWith(
                    prayerAlerts: <PrayerSlot>{
                      for (final s in _settings.prayerAlerts)
                        if (s != slot) s,
                      if (v) slot,
                    },
                  ),
                ),
              ),
            ),
          SwitchListTile(
            title: Text(l.rmFasting),
            value: _settings.fasting,
            onChanged: (v) =>
                unawaited(_change(_settings.copyWith(fasting: v))),
          ),
          if (fasting ||
              soon ||
              _settings.iftarAlert ||
              _settings.suhoorAlert ||
              _settings.waterAlert) ...<Widget>[
            SwitchListTile(
              title: Text(l.prayerIftarAlert),
              value: _settings.iftarAlert,
              onChanged: (v) =>
                  unawaited(_change(_settings.copyWith(iftarAlert: v))),
            ),
            SwitchListTile(
              title: Text(l.prayerSuhoorAlert),
              value: _settings.suhoorAlert,
              onChanged: (v) {
                unawaited(_change(_settings.copyWith(suhoorAlert: v)));
                if (v) {
                  unawaited(ref.read(localRemindersProvider).ensureExact());
                }
              },
            ),
            SwitchListTile(
              title: Text(l.rmWaterAlert),
              subtitle: Text(l.rmWaterHint),
              value: _settings.waterAlert,
              onChanged: (v) =>
                  unawaited(_change(_settings.copyWith(waterAlert: v))),
            ),
          ],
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
          if (fasting) const ThirstCard(),
        ],
      ),
    );
  }
}
