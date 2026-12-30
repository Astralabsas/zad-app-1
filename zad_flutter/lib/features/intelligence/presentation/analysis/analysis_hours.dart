/// «إمتى بتصرف»: the week by parts of the day, darker to brighter.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/intelligence/domain/analysis_view.dart';
import 'package:zad/features/intelligence/domain/category_shown.dart';
import 'package:zad/features/intelligence/presentation/analysis/analysis_format.dart';
import 'package:zad/shared/worlds/world_card.dart';

/// Saturday first.
const List<int> _week = <int>[6, 7, 1, 2, 3, 4, 5];

/// The card.
class AnalysisHours extends StatefulWidget {
  /// Creates it for [view], which has at least one cell.
  const new({required this.view, required this.currency, super.key});

  /// The answer.
  final AnalysisView view;

  /// Shown after money.
  final String currency;

  @override
  State<AnalysisHours> createState() => _AnalysisHoursState();
}

class _AnalysisHoursState extends State<AnalysisHours> {
  (int, int)? _picked;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final cells = <(int, int), HeatCell>{
      for (final c in widget.view.heat) (c.dow, c.slot): c,
    };
    // Until a tap: the dearest cell.
    final best = widget.view.heat.reduce((a, b) => b.amount > a.amount ? b : a);
    final at = _picked ?? (best.dow, best.slot);
    final cell = cells[at];
    final slots = <String>[l.anMorning, l.anNoon, l.anEvening, l.anNight];
    final muted = ZadType.bodySmall.copyWith(
      color: ZadWorldColors.darkInkMuted,
    );
    final labelWidth = MediaQuery.textScalerOf(context).scale(56);
    final name = l.anCellName(weekdayName(l, at.$1), slots[at.$2]);
    return ZadWorldCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              SizedBox(width: labelWidth),
              for (final s in slots)
                Expanded(
                  child: Text(s, textAlign: TextAlign.center, style: muted),
                ),
            ],
          ),
          for (final d in _week)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: labelWidth,
                    child: Text(weekdayName(l, d), style: muted),
                  ),
                  for (var s = 0; s < 4; s++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(start: 3),
                        child: Semantics(
                          button: true,
                          selected: at == (d, s),
                          label: l.anCellLabel(
                            weekdayName(l, d),
                            slots[s],
                            cells[(d, s)] == null
                                ? l.anCellNone
                                : amount(
                                    cells[(d, s)]!.amount,
                                    widget.currency,
                                  ),
                          ),
                          child: GestureDetector(
                            onTap: () => setState(() => _picked = (d, s)),
                            child: Container(
                              height: 44,
                              decoration: BoxDecoration(
                                color: cells[(d, s)] == null
                                    ? ZadWorldColors.darkInk.withValues(
                                        alpha: 0.04,
                                      )
                                    : ZadWorldColors
                                          .hourLevels[cells[(d, s)]!.level - 1],
                                borderRadius: BorderRadius.circular(7),
                                border: at == (d, s)
                                    ? Border.all(
                                        color: ZadWorldColors.darkInk,
                                        width: 2,
                                      )
                                    : null,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: ZadSpacing.md),
          Text.rich(
            TextSpan(
              children: <InlineSpan>[
                TextSpan(
                  text: cell == null
                      ? name
                      : l.anCellSum(name, amount(cell.amount, widget.currency)),
                  style: const TextStyle(
                    color: ZadWorldColors.darkInk,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                TextSpan(
                  text: cell == null
                      ? l.anCellEmpty
                      : cell.top == kNoCategory
                      ? l.anCellTimes(l.anOnce(cell.n))
                      : l.anCellRest(l.anOnce(cell.n), cell.top),
                ),
              ],
            ),
            style: muted,
          ),
          const SizedBox(height: ZadSpacing.sm),
          Wrap(
            spacing: 3,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(l.anLess, style: muted),
              for (final c in ZadWorldColors.hourLevels)
                Container(
                  width: 16,
                  height: 9,
                  decoration: BoxDecoration(
                    color: c,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              Text(l.anMoreSince(shortDay(widget.view.heatFrom)), style: muted),
            ],
          ),
        ],
      ),
    );
  }
}
