/// The cards of a fast under the prayer times (item 48): the pantry at suhoor,
/// medicine times, the household's suhoor and the member's own sleep plan.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:timezone/timezone.dart' as tz;
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/alerts/application/local_reminders.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/navigation/destinations.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/pharmacy/data/pharmacy_repository.dart';
import 'package:zad/shared/prayer/data/suhoor_repository.dart';
import 'package:zad/shared/prayer/domain/fasting.dart';
import 'package:zad/shared/prayer/domain/prayer_day.dart';

/// Minutes after midnight on the screen's clock.
String _clock(BuildContext context, int minutes) =>
    DateFormat.jm(Localizations.localeOf(context).toString())
        .format(DateTime(2000, 1, 1, 0, minutes % (24 * 60)));

int _minutes(DateTime t) => t.hour * 60 + t.minute;

/// The pantry's thirsty and helpful names, under the general advice.
class ThirstCard extends ConsumerWidget {
  /// Creates the card.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final found = suhoorPantry(<String>[
      for (final i in ref.watch(pantryControllerProvider).items)
        if (i.quantity > 0) i.itemName,
    ]);
    return Card(
      child: ListTile(
        title: Text(l.prayerThirstTitle),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(l.prayerThirstBody),
            if (found.easy.isNotEmpty)
              Text(l.rmEasyOn(found.easy.take(8).join(' · '))),
            if (found.good.isNotEmpty)
              Text(l.rmPrefer(found.good.take(8).join(' · '))),
          ],
        ),
      ),
    );
  }
}

/// A calm word when a scheduled dose falls between Fajr and Maghrib. It only
/// points to the doctor: no dose reminder is touched.
class FastingDoseCard extends ConsumerWidget {
  /// Creates the card for a day's [fajr] and [maghrib] on the account clock.
  const new({required this.fajr, required this.maghrib, super.key});

  /// Today's Fajr.
  final DateTime fajr;

  /// Today's Maghrib.
  final DateTime maghrib;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final any = medicinesToRemind(ref.read(pharmacyRepositoryProvider).cached())
        .any(
          (m) => m.doseTimes.any(
            (t) => doseWhileFasting(
              t.hour * 60 + t.minute,
              fajr: _minutes(fajr),
              maghrib: _minutes(maghrib),
            ),
          ),
        );
    if (!any) return const SizedBox.shrink();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(ZadSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(l.rmMedsTitle, style: Theme.of(context).textTheme.titleMedium),
            Text(l.rmMedsBody),
            TextButton(
              onPressed: () => unawaited(
                ZadScreens.showHouseholdSection(
                  context,
                  HouseholdSection.pharmacy,
                ),
              ),
              child: Text(l.rmOpenPharmacy),
            ),
          ],
        ),
      ),
    );
  }
}

/// The household's suhoor time and the member's own night around it.
class SuhoorCards extends ConsumerStatefulWidget {
  /// Creates the cards for the coming [fajr] on the account clock.
  const new({required this.fajr, super.key});

  /// The next Fajr.
  final tz.TZDateTime fajr;

  @override
  ConsumerState<SuhoorCards> createState() => _SuhoorCardsState();
}

class _SuhoorCardsState extends ConsumerState<SuhoorCards> {
  late final SuhoorRepository _repo = ref.read(suhoorRepositoryProvider);
  late int? _household = _repo.cachedHouseholdTime();
  SuhoorFit? _fit;
  ({int bed, int wake})? _sleep;
  bool _sleepKnown = false;
  int? _busy;

  int get _fajr => _minutes(widget.fajr);

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final household = await _repo.refreshHouseholdTime();
    if (mounted) setState(() => _household = household);
    await _loadFit();
    await _loadOwn();
  }

  /// A child's phone computes by itself and sends nothing.
  Future<void> _loadFit() async {
    if (ref.read(isChildRoleProvider) ||
        ref.read(familyControllerProvider).family == null) {
      return;
    }
    try {
      final fit = await _repo.fit(widget.fajr, _fajr);
      if (mounted) setState(() => _fit = fit);
    } on Object catch (e) {
      debugPrint('suhoor fit failed: $e');
    }
  }

  Future<void> _loadOwn() async {
    try {
      final view = ref.read(familyControllerProvider);
      final sleep = await _repo.sleepWindow();
      final busy = await _repo.firstBusy(
        widget.fajr,
        memberId: view.family?.me(view.userId)?.id,
        localOf: (at) => tz.TZDateTime.from(at, widget.fajr.location),
      );
      if (!mounted) return;
      setState(() {
        _sleep = sleep;
        _busy = busy;
        _sleepKnown = true;
      });
    } on Object catch (e) {
      debugPrint('sleep plan read failed: $e');
    }
  }

  void _say(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  Future<int?> _pick(String help, int initial) async {
    final picked = await showTimePicker(
      context: context,
      helpText: help,
      initialTime: TimeOfDay(hour: initial ~/ 60 % 24, minute: initial % 60),
    );
    return picked == null ? null : picked.hour * 60 + picked.minute;
  }

  Future<void> _setHousehold(int minutes) async {
    final l = context.l10n;
    if (minutes >= _fajr) return _say(l.rmBeforeFajr);
    try {
      await _repo.setHouseholdTime(minutes);
      if (!mounted) return;
      setState(() => _household = minutes);
      await ref.read(localRemindersProvider).syncPrayer();
      await _loadFit();
    } on Object catch (e) {
      debugPrint('suhoor time save failed: $e');
      if (mounted) _say(l.rmSaveFailed);
    }
  }

  Future<void> _chooseHousehold() async {
    final picked = await _pick(
      context.l10n.rmFamilyTitle,
      _household ?? _fit?.suggested ?? _fajr - 45,
    );
    if (picked != null && mounted) await _setHousehold(picked);
  }

  Future<void> _askSleep() async {
    final l = context.l10n;
    final bed = await _pick(l.rmPlanBed, _sleep?.bed ?? 23 * 60);
    if (bed == null || !mounted) return;
    final wake = await _pick(l.rmPlanWake, _sleep?.wake ?? 7 * 60);
    if (wake == null || !mounted) return;
    try {
      if (!await _repo.saveSleepWindow(bed, wake)) {
        if (mounted) _say(l.rmSleepRange);
        return;
      }
      await _loadOwn();
      await _loadFit();
    } on Object catch (e) {
      debugPrint('sleep window save failed: $e');
      if (mounted) _say(l.rmSaveFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final inFamily = ref.watch(familyControllerProvider).family != null;
    final child = ref.watch(isChildRoleProvider);
    final fit = _fit;
    final suggested = fit?.suggested;
    final shown = _household ?? suggested;
    final notSuited = fit?.notSuited[shown] ?? const <String>[];
    final sleep = _sleep;
    final plan = sleep == null
        ? null
        : sleepPlan(
            bed: sleep.bed,
            wake: sleep.wake,
            suhoor: _household != null && _household! < _fajr
                ? _household!
                : _fajr - PrayerSettings.suhoorLead.inMinutes,
            fajr: _fajr,
            busy: _busy,
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (inFamily)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(ZadSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    l.rmFamilyTitle,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    _household == null
                        ? l.rmFamilyNone
                        : l.rmFamilyTime(_clock(context, _household!)),
                  ),
                  if (suggested != null && suggested != _household)
                    Text(l.rmFamilySuggest(_clock(context, suggested))),
                  if (notSuited.isNotEmpty)
                    Text(l.rmNotSuit(notSuited.join(' · '))),
                  if (fit != null && fit.unknown > 0)
                    Text(l.rmUnknown(fit.unknown)),
                  if (!child)
                    Wrap(
                      spacing: ZadSpacing.sm,
                      children: <Widget>[
                        TextButton(
                          onPressed: () => unawaited(_chooseHousehold()),
                          child: Text(l.rmFamilySet),
                        ),
                        if (suggested != null && suggested != _household)
                          TextButton(
                            onPressed: () =>
                                unawaited(_setHousehold(suggested)),
                            child: Text(l.rmFamilyUse),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        if (_sleepKnown)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(ZadSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    l.rmPlanTitle,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (plan == null) Text(l.rmPlanAsk),
                  if (plan?.first case final first?)
                    Text(
                      l.rmPlanFirst(
                        _clock(context, first.from),
                        _clock(context, first.to),
                      ),
                    ),
                  if (plan?.second case final second?)
                    Text(
                      l.rmPlanSecond(
                        _clock(context, second.from),
                        _clock(context, second.to),
                      ),
                    ),
                  if (plan != null && plan.nap > 0) Text(l.rmPlanNap(plan.nap)),
                  if (plan != null && _busy != null)
                    Text(l.rmPlanBusy(_clock(context, _busy!))),
                  TextButton(
                    onPressed: () => unawaited(_askSleep()),
                    child: Text(l.rmPlanSet),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
