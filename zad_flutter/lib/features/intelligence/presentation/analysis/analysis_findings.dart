/// «اللي زاد اكتشفه»: each finding as a sentence, two bars and the days it
/// stands on.
library;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/intelligence/domain/analysis_view.dart';
import 'package:zad/features/intelligence/domain/category_shown.dart';
import 'package:zad/features/intelligence/presentation/analysis/analysis_format.dart';
import 'package:zad/shared/worlds/world_card.dart';

/// One side of a comparison.
typedef FindingBar = ({String label, num value, String suffix});

/// A finding in words: the short line, the sentence, a note and two bars.
typedef FindingText = ({
  String title,
  String say,
  String? note,
  List<FindingBar> bars,
});

/// Every finding's words, in one place.
FindingText findingText(ZadL10n l, AnalysisFinding f, String currency) {
  num n(String key) => switch (f.facts[key]) {
    final num v => v,
    _ => 0,
  };
  String s(String key) => '${f.facts[key] ?? ''}';
  String date(String key) {
    final d = DateTime.tryParse(s(key));
    return d == null ? '' : shortDay(d);
  }

  // «3 مرات», «3.2 مرة»: a whole ratio loses its «.0».
  num times() {
    final r = n('ratio');
    return r == r.roundToDouble() ? r.toInt() : r;
  }

  FindingBar bar(String label, String key, [String suffix = '']) =>
      (label: label, value: n(key), suffix: suffix);
  FindingText make(
    String title,
    String say, [
    List<FindingBar> bars = const <FindingBar>[],
    String? note,
  ]) => (title: title, say: say, note: note, bars: bars);

  switch (f.id) {
    case FindingId.peakWeekday:
      final day = weekdayName(l, n('dow'));
      return make(l.anPeakTitle(day), l.anPeakSay(day, times()), <FindingBar>[
        bar(day, 'avg'),
        bar(l.anOtherDays, 'other_avg'),
      ], l.anSince(date('since')));
    case FindingId.dearDay:
      final pct = n('share_pct').round();
      final title = l.anDearTitle(date('date'), pct);
      return make(
        title,
        // A row with no name says nothing about what it was.
        s('top') == kNoCategory
            ? title
            : l.anDearSay(date('date'), pct, s('top')),
        <FindingBar>[bar(l.anThatDay, 'amount'), bar(l.anUsualDay, 'avg_day')],
      );
    case FindingId.paydayWeek:
      return make(l.anPaydayTitle, l.anPaydaySay(times()), <FindingBar>[
        bar(l.anFirstWeek, 'avg'),
        bar(l.anLater, 'later_avg'),
      ], l.anSince(date('start')));
    case FindingId.categoryMoved:
      final name = categoryShown(s('category'), l);
      final rawPct = f.facts['change_pct'];
      final pct = rawPct is num ? rawPct.round() : 0;
      final fresh = rawPct == null;
      final gone = f.facts['now'] == 0;
      final title = fresh
          ? l.anCategoryNew(name)
          : gone
          ? l.anCategoryGone(name)
          : pct > 0
          ? l.anCategoryUp(name, pct)
          : l.anCategoryDown(name, pct.abs());
      return make(
        title,
        fresh || gone ? title : l.anOnPrevious(title),
        <FindingBar>[
          bar(l.anThisPeriod, 'now'),
          bar(l.anPreviousPeriod, 'prev'),
        ],
      );
    case FindingId.topPlace:
      return make(
        l.anPlaceTitle(s('place')),
        l.anPlaceSay(
          s('place'),
          l.anTimes(n('times').round()),
          amount(n('avg'), currency),
        ),
        const <FindingBar>[],
        l.anPlaceTotal(amount(n('amount'), currency)),
      );
    case FindingId.priceRise:
      final pct = n('change_pct').round();
      return make(
        l.anPriceSay(s('item'), pct),
        l.anPriceSayLast(s('item'), pct),
        <FindingBar>[
          bar(l.anOnDate(date('now_date')), 'now'),
          bar(l.anOnDate(date('was_date')), 'was'),
        ],
      );
    case FindingId.smallTrips:
      return make(
        l.anSmallTitle,
        l.anSmallSay(n('small').round(), l.anTripsOf(n('trips').round())),
        <FindingBar>[bar(l.anSmallTrips, 'small'), bar(l.anBigTrips, 'big')],
      );
    case FindingId.visitsCost:
      return make(l.anVisitsTitle, l.anVisitsSay(times()), <FindingBar>[
        bar(l.anWithVisit, 'with'),
        bar(l.anWithoutVisit, 'without'),
      ]);
    case FindingId.busyDoses:
      return make(
        l.anBusyTitle,
        l.anBusySay(n('busy_pct').round()),
        <FindingBar>[
          bar(l.anBusyDays, 'busy_pct', '%'),
          bar(l.anHomeDays, 'calm_pct', '%'),
        ],
      );
    case FindingId.waste:
      final things = l.anThrown(n('n').round());
      final items = f.facts['items'];
      return make(
        l.anWasteTitle(things),
        l.anWasteSay(things, items is List ? items.join(l.anListSep) : ''),
      );
  }
}

/// The section: three findings, then the rest on a tap.
class AnalysisFindings extends StatelessWidget {
  /// Creates it.
  const new({
    required this.findings,
    required this.currency,
    required this.lit,
    required this.all,
    required this.onShow,
    required this.onAsk,
    required this.onMore,
    super.key,
  });

  /// Strongest first.
  final List<AnalysisFinding> findings;

  /// Shown after money.
  final String currency;

  /// The one whose days are lit.
  final FindingId? lit;

  /// Whether all are shown.
  final bool all;

  /// Lights or unlights.
  final ValueChanged<FindingId> onShow;

  /// Sends a question.
  final ValueChanged<String> onAsk;

  /// Shows the rest.
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      for (final f in all ? findings : findings.take(3)) ...<Widget>[
        _Finding(
          finding: f,
          text: findingText(context.l10n, f, currency),
          on: lit == f.id,
          onShow: () => onShow(f.id),
          onAsk: onAsk,
        ),
        const SizedBox(height: ZadSpacing.md),
      ],
      if (!all && findings.length > 3)
        TextButton(
          onPressed: onMore,
          style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
          child: Text(context.l10n.anMore(findings.length - 3)),
        ),
    ],
  );
}

class _Finding extends StatelessWidget {
  const new({
    required this.finding,
    required this.text,
    required this.on,
    required this.onShow,
    required this.onAsk,
  });

  final AnalysisFinding finding;
  final FindingText text;
  final bool on;
  final VoidCallback onShow;
  final ValueChanged<String> onAsk;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final muted = ZadType.bodySmall.copyWith(
      color: ZadWorldColors.darkInkMuted,
    );
    final most = text.bars.fold<num>(1, (m, b) => b.value > m ? b.value : m);
    final color = finding.link.isEmpty
        ? ZadWorldColors.areaMoney
        : areaColor(finding.link.first);
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(ZadRadii.cardLarge),
        border: on
            ? Border.all(color: ZadWorldColors.darkGlow, width: 1.5)
            : null,
      ),
      child: ZadWorldCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Wrap(
              spacing: ZadSpacing.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                for (final area in finding.link) ...<Widget>[
                  Icon(Icons.circle, size: 9, color: areaColor(area)),
                  Text(areaName(l, area), style: muted),
                ],
              ],
            ),
            const SizedBox(height: ZadSpacing.xs),
            Text(
              text.say,
              style: ZadType.titleMedium.copyWith(
                color: ZadWorldColors.darkInk,
              ),
            ),
            if (text.bars.isNotEmpty) const SizedBox(height: ZadSpacing.md),
            for (final (i, b) in text.bars.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: ZadSpacing.sm),
                child: Row(
                  children: <Widget>[
                    SizedBox(width: 96, child: Text(b.label, style: muted)),
                    const SizedBox(width: ZadSpacing.sm),
                    Expanded(
                      child: FractionallySizedBox(
                        alignment: AlignmentDirectional.centerStart,
                        widthFactor: (b.value / most).clamp(0.01, 1).toDouble(),
                        child: Container(
                          height: 11,
                          decoration: BoxDecoration(
                            color: i == 0
                                ? color
                                : ZadWorldColors.darkInk.withValues(
                                    alpha: 0.34,
                                  ),
                            borderRadius:
                                const BorderRadiusDirectional.horizontal(
                                  end: Radius.circular(4),
                                ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: ZadSpacing.sm),
                    Text(
                      '${_barFigure(b.value)}${b.suffix}',
                      style: ZadType.labelLarge.copyWith(
                        color: ZadWorldColors.darkInk,
                      ),
                    ),
                  ],
                ),
              ),
            if (text.note case final note?) Text(note, style: muted),
            const SizedBox(height: ZadSpacing.sm),
            Wrap(
              spacing: ZadSpacing.sm,
              runSpacing: ZadSpacing.sm,
              children: <Widget>[
                if (finding.days.isNotEmpty)
                  TextButton(
                    onPressed: onShow,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      backgroundColor: ZadWorldColors.darkRaised,
                      foregroundColor: ZadWorldColors.darkInk,
                    ),
                    child: Text(on ? l.anResetPlot : l.anShowDays),
                  ),
                TextButton(
                  onPressed: () => onAsk(l.anAskFinding(text.say)),
                  style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
                  child: Text(l.anAskZad),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

String _barFigure(num value) =>
    value.abs() < 100 && value != value.roundToDouble()
    ? NumberFormat('#,##0.##', 'en').format(value)
    : figure(value);
