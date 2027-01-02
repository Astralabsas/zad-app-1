/// Under «المتاح»: what can be spent a day and how long it has to last
/// (weighed for the coming week's outings), then how much of the spending زاد
/// is seeing. Both stood on the old home only and left with it.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/l10n/app_language.dart';
import 'package:zad/core/period/budget_period.dart';
import 'package:zad/features/budget/presentation/coverage_note.dart';
import 'package:zad/features/budget/presentation/metrics_duo.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/budget/data/upcoming_outings.dart';
import 'package:zad/shared/budget/domain/event_day_budget.dart';
import 'package:zad/shared/budget/domain/spend_coverage.dart';
import 'package:zad/shared/day_close/presentation/close_day_sheet.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';

/// The cards; nothing before the server has given a cycle.
class BudgetDaily extends ConsumerWidget {
  /// Creates the cards.
  const new({required this.view, required this.currency, super.key});

  /// The budget.
  final BudgetView view;

  /// The account's currency, as the screen writes it.
  final String currency;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = view.snapshot;
    if (snapshot == null ||
        snapshot.cycleStart == null ||
        snapshot.cycleEnd == null) {
      return const SizedBox.shrink();
    }
    // The period the money came from, never recomputed here: the server's
    // `days_left` is what its daily figure was divided by.
    final period = BudgetPeriod.fromServer(
      cycleStart: snapshot.cycleStart!,
      cycleEnd: snapshot.cycleEnd!,
      timeZone: snapshot.timeZone,
    );
    final now = ref.read(nowProvider)();
    final days = math.max(1, period.daysToLiveOn(now));
    final coverage = spendCoverage(
      // Queued spending included, like every other «spent» on screen.
      spent: view.spent,
      cap: snapshot.cycleMoney,
      capConfirmed: snapshot.limitConfirmed,
      cycleLengthDays: snapshot.cycleLengthDays,
      daysLeft: snapshot.daysLeft,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (view.spendable case final spendable?) ...<Widget>[
          const SizedBox(height: ZadSpacing.md),
          BudgetMetricsDuo(
            spendable: spendable,
            daysLeft: days,
            event: _eventDay(ref, spendable, days, now),
            currency: currency,
            payday: period.isCalendarMonth ? null : period.periodEnd,
          ),
        ],
        if (coverage != null) ...<Widget>[
          const SizedBox(height: ZadSpacing.md),
          CoverageNote(
            coverage: coverage,
            // Closing the day is what lets Zad see more tonight; the sheet
            // also links the bank.
            onTap: () => showCloseDaySheet(context, ref),
          ),
        ],
      ],
    );
  }

  /// The day's share once outings in the coming week are weighed in
  /// (الشريحة ٤٢). Null while the week's appointments load, or when none is
  /// an outing — the plain division then stands.
  ({EventDayBudget budget, String caption})? _eventDay(
    WidgetRef ref,
    double spendable,
    int daysLeft,
    DateTime now,
  ) {
    final outings = ref.watch(upcomingOutingsProvider).value;
    if (outings == null || outings.isEmpty) return null;
    final tz.Location zone;
    try {
      zone = tz.getLocation(ref.watch(accountTimeZoneProvider));
    } on Object {
      return null;
    }
    DateTime local(DateTime utc) => tz.TZDateTime.from(utc.toUtc(), zone);
    final e = eventDayBudget(
      spendable: spendable,
      daysLeft: daysLeft,
      appointments: outings,
      now: now,
      toLocal: local,
    );
    if (e == null) return null;
    final day = local(now).add(Duration(days: e.eventInDays));
    return (
      budget: e,
      caption: eventDayCaption(
        e,
        weekday: day.weekday,
        l10n: ref.read(zadL10nProvider),
      ),
    );
  }
}
