/// The hero card: the figure, the plot and the five areas under it, for the
/// whole period or for the day the finger is on.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:zad/core/design/components/zad_pressable.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/intelligence/domain/analysis_view.dart';
import 'package:zad/features/intelligence/presentation/analysis/analysis_format.dart';
import 'package:zad/features/intelligence/presentation/analysis/analysis_plot.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/worlds/world_card.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// Where an area's row goes.
void _open(BuildContext context, AnalysisArea area) {
  final world = switch (area) {
    AnalysisArea.money => ZadWorld.tx,
    AnalysisArea.house => ZadWorld.inv,
    AnalysisArea.health => ZadWorld.ph,
    AnalysisArea.family => ZadWorld.family,
    AnalysisArea.zad => null,
  };
  if (world == null) {
    unawaited(ZadScreens.showAgentActionLog(context));
  } else {
    final open = ZadScreens.worldScreen(world);
    if (open != null) unawaited(open(context));
  }
}

/// One row's words.
typedef _Line = ({
  AnalysisArea area,
  String text,
  String value,
  String? was,
  bool off,
});

/// The hero card.
class AnalysisHero extends StatelessWidget {
  /// Creates it.
  const new({
    required this.view,
    required this.currency,
    required this.selected,
    required this.lit,
    required this.onPick,
    required this.plotKey,
    super.key,
  });

  /// The answer.
  final AnalysisView view;

  /// Shown after money.
  final String currency;

  /// The picked point.
  final int? selected;

  /// A finding's days.
  final List<DateTime>? lit;

  /// Picks, or clears with null.
  final ValueChanged<int?> onPick;

  /// To scroll back to the plot.
  final Key plotKey;

  String _caption(ZadL10n l, int? i) {
    if (i == null) {
      return view.days <= 7
          ? l.anCaptionWeek
          : view.days <= 30
          ? l.anCaptionMonth
          : l.anCaptionQuarter;
    }
    final p = view.points[i];
    return view.step > 1
        ? l.anCaptionSpan(shortDay(p.day), shortDay(p.to))
        : l.anCaptionDay(weekdayName(l, p.day.weekday), shortDay(p.day));
  }

  num _spent(int? i) => i == null ? view.totals.spent : view.points[i].spent;

  List<_Line> _period(ZadL10n l) {
    final t = view.totals;
    final z = t.prev;
    String? was(int? v) => v == null ? null : l.anWas(v);
    final top = t.topDay;
    return <_Line>[
      (
        area: AnalysisArea.money,
        text: top == null
            ? l.anNoExpenseYet
            : l.anTopDay(shortDay(top.day), amount(top.spent, currency)),
        value: l.anPerDay(amount(t.avgDay, currency)),
        was: null,
        off: t.txns == 0,
      ),
      (
        area: AnalysisArea.house,
        text: t.trips > 0 ? l.anInTrips(l.anTrips(t.trips)) : l.anScanReceipt,
        value: t.items > 0 ? l.anItems(t.items) : '—',
        was: t.items > 0 ? was(z?.items) : null,
        off: t.items == 0,
      ),
      (
        area: AnalysisArea.health,
        text: t.due > 0
            ? l.anDosesOfTotal(t.taken, t.due)
            : l.anNoDosesRecorded,
        value: t.dosePct == null ? '—' : '${t.dosePct}%',
        was: null,
        off: t.due == 0,
      ),
      (
        area: AnalysisArea.family,
        text: t.visits == 0
            ? l.anNoVisits
            : t.tasks > 0
            ? l.anVisits(t.visits)
            : '',
        value: t.tasks > 0
            ? l.anTasks(t.tasks)
            : t.visits > 0
            ? l.anVisits(t.visits)
            : '—',
        was: t.tasks > 0 ? was(z?.tasks) : null,
        off: t.visits == 0 && t.tasks == 0,
      ),
      (
        area: AnalysisArea.zad,
        text: t.zad > 0
            ? l.anZadDays(l.anActiveDays(t.zadDays))
            : l.anZadNothingYet,
        value: t.zad > 0 ? l.anActs(t.zad) : '—',
        was: t.zad > 0 ? was(z?.zad) : null,
        off: t.zad == 0,
      ),
    ];
  }

  List<_Line> _day(ZadL10n l, AnalysisPoint p) {
    final family = <String>[
      ...p.visits,
      if (p.tasks > 0) l.anTasksDone(p.tasks),
    ];
    final count = p.visits.length + p.tasks;
    return <_Line>[
      (
        area: AnalysisArea.money,
        text: p.top.isEmpty
            ? l.anNoExpense
            : p.top
                  .map((t) => '${t.name} ${amount(t.amount, currency)}')
                  .join(l.anListSep),
        value: p.n > 0 ? amount(p.spent, currency) : '—',
        was: null,
        off: p.n == 0,
      ),
      (
        area: AnalysisArea.house,
        text: p.trips > 0 ? l.anTrips(p.trips) : l.anNoPurchases,
        value: p.items > 0 ? l.anItems(p.items) : '—',
        was: null,
        off: p.items == 0,
      ),
      (
        area: AnalysisArea.health,
        text: p.due == 0
            ? l.anNoDoses
            : p.taken >= p.due
            ? l.anAllDoses
            : l.anDosesUnrecorded(p.due - p.taken),
        value: p.due > 0 ? l.anOf(p.taken, p.due) : '—',
        was: null,
        off: p.due == 0,
      ),
      (
        area: AnalysisArea.family,
        text: family.isEmpty ? l.anNoFamily : family.join(l.anListSep),
        value: count > 0 ? '$count' : '—',
        was: null,
        off: count == 0,
      ),
      (
        area: AnalysisArea.zad,
        text: p.zadSaid ?? (p.zad > 0 ? l.anZadSorted : l.anZadIdle),
        value: p.zad > 0 ? l.anActs(p.zad) : '—',
        was: null,
        off: p.zad == 0,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final i = selected;
    final p = i == null ? null : view.points[i];
    final weekly = view.step > 1;
    final still = MediaQuery.disableAnimationsOf(context);
    final change = view.totals.changePct;
    final muted = ZadType.bodySmall.copyWith(
      color: ZadWorldColors.darkInkMuted,
    );
    return ZadWorldCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // On a narrow phone with big text the pill or the arrows go under.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: ZadSpacing.md,
            runSpacing: ZadSpacing.xs,
            children: <Widget>[
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(_caption(l, i), style: muted),
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(end: _spent(i).toDouble()),
                    duration: still
                        ? Duration.zero
                        : const Duration(milliseconds: 400),
                    curve: Curves.easeOutCubic,
                    builder: (context, v, _) => Text.rich(
                      TextSpan(
                        text: figure(v),
                        style: ZadType.figure(38)
                            .copyWith(color: ZadWorldColors.darkInk),
                        children: <InlineSpan>[
                          TextSpan(text: ' $currency', style: muted),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              if (i != null)
                // Time runs left to right, so the earlier day is on the left;
                // the scope also keeps the arrows from being mirrored.
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      _Step(
                        icon: Icons.chevron_left,
                        tooltip: l.anPrev(weekly ? 'yes' : 'no'),
                        onTap: i == 0 ? null : () => onPick(i - 1),
                      ),
                      const SizedBox(width: ZadSpacing.xs),
                      _Step(
                        icon: Icons.chevron_right,
                        tooltip: l.anNext(weekly ? 'yes' : 'no'),
                        onTap: i == view.points.length - 1
                            ? null
                            : () => onPick(i + 1),
                      ),
                    ],
                  ),
                )
              else if (change != null && change != 0)
                AnalysisChangePill(change: change),
            ],
          ),
          const SizedBox(height: ZadSpacing.sm),
          AnalysisPlot(
            key: plotKey,
            view: view,
            selected: i,
            lit: lit,
            onPick: onPick,
            valueOf: (at) =>
                '${at == null ? l.anPlotAll : _caption(l, at)}: '
                '${amount(_spent(at), currency)}',
          ),
          const SizedBox(height: ZadSpacing.xs),
          Text(
            lit != null
                ? l.anHintLit
                : i != null
                ? l.anHintPicked
                : l.anHintIdle(weekly ? 'yes' : 'no'),
            style: muted,
          ),
          const SizedBox(height: ZadSpacing.sm),
          for (final line in p == null ? _period(l) : _day(l, p))
            _AreaRow(line: line),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const new({required this.icon, required this.tooltip, required this.onTap});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    onPressed: onTap,
    icon: Icon(icon),
    style: IconButton.styleFrom(
      fixedSize: const Size(44, 44),
      foregroundColor: ZadWorldColors.darkInk,
      backgroundColor: ZadWorldColors.darkRaised,
      disabledBackgroundColor: ZadWorldColors.darkRaised.withValues(
        alpha: 0.35,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ZadRadii.chip),
      ),
    ),
  );
}

/// More or less than the period before.
class AnalysisChangePill extends StatelessWidget {
  /// Creates it for a change in percent.
  const new({required this.change, super.key});

  /// The change in percent; negative is less.
  final int change;

  @override
  Widget build(BuildContext context) {
    if (change == 0) return const SizedBox.shrink();
    final l = context.l10n;
    final color = change > 0
        ? ZadWorldColors.achievements
        : ZadWorldColors.darkGlow;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(ZadRadii.pill),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: ZadSpacing.md,
          vertical: ZadSpacing.xs,
        ),
        child: Text(
          change > 0 ? l.anPillUp(change) : l.anPillDown(change.abs()),
          style: ZadType.labelLarge.copyWith(color: color),
        ),
      ),
    );
  }
}

class _AreaRow extends StatelessWidget {
  const new({required this.line});

  final _Line line;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final ink = line.off
        ? ZadWorldColors.darkInk.withValues(alpha: 0.58)
        : ZadWorldColors.darkInk;
    final muted = ZadType.bodySmall.copyWith(
      color: line.off ? ink : ZadWorldColors.darkInkMuted,
    );
    return ZadPressable(
      onPressed: () => _open(context, line.area),
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(vertical: ZadSpacing.xs),
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: ZadWorldColors.darkOutline)),
        ),
        child: LayoutBuilder(
          builder: (context, c) => Row(
            children: <Widget>[
              Icon(Icons.circle, size: 9, color: areaColor(line.area)),
              const SizedBox(width: ZadSpacing.sm),
              SizedBox(
                width: MediaQuery.textScalerOf(context).scale(48),
                child: Text(
                  areaName(l, line.area),
                  style: ZadType.bodyMedium.copyWith(color: ink),
                ),
              ),
              const SizedBox(width: ZadSpacing.sm),
              Expanded(child: Text(line.text, style: muted)),
              const SizedBox(width: ZadSpacing.sm),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: c.maxWidth * 0.34),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      line.value,
                      textAlign: TextAlign.end,
                      style: ZadType.titleSmall.copyWith(color: ink),
                    ),
                    if (line.was case final was?)
                      Text(
                        was,
                        style: ZadType.labelMedium.copyWith(
                          color: ZadWorldColors.darkInkMuted,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
