/// «الفلوس راحت فين»: each category's bar, the period before as a mark on it,
/// and its places on a tap.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/components/zad_pressable.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/intelligence/domain/analysis_view.dart';
import 'package:zad/features/intelligence/domain/category_shown.dart';
import 'package:zad/features/intelligence/presentation/analysis/analysis_format.dart';
import 'package:zad/shared/worlds/world_card.dart';

/// The card.
class AnalysisCategories extends StatefulWidget {
  /// Creates it.
  const new({required this.categories, required this.currency, super.key});

  /// Largest first.
  final List<AnalysisCategory> categories;

  /// Shown after money.
  final String currency;

  @override
  State<AnalysisCategories> createState() => _AnalysisCategoriesState();
}

class _AnalysisCategoriesState extends State<AnalysisCategories> {
  String? _open;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final cur = widget.currency;
    var most = 1.0;
    for (final c in widget.categories) {
      for (final v in <num>[c.amount, c.prev ?? 0]) {
        if (v > most) most = v.toDouble();
      }
    }
    final muted = ZadType.bodySmall.copyWith(
      color: ZadWorldColors.darkInkMuted,
    );
    const ink = ZadWorldColors.darkInk;
    return ZadWorldCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final c in widget.categories)
            Semantics(
              expanded: c.places.isEmpty ? null : _open == c.name,
              child: ZadPressable(
                onPressed: c.places.isEmpty
                    ? null
                    : () => setState(
                        () => _open = _open == c.name ? null : c.name,
                      ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: ZadSpacing.sm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              categoryShown(c.name, l),
                              style: ZadType.bodyMedium.copyWith(color: ink),
                            ),
                          ),
                          Text('${c.sharePct}%', style: muted),
                          const SizedBox(width: ZadSpacing.md),
                          Text(
                            amount(c.amount, widget.currency),
                            style: ZadType.titleSmall.copyWith(color: ink),
                          ),
                        ],
                      ),
                      const SizedBox(height: ZadSpacing.xs),
                      LayoutBuilder(
                        builder: (context, box) => SizedBox(
                          height: 18,
                          child: Stack(
                            children: <Widget>[
                              Positioned.fill(
                                top: 3,
                                bottom: 3,
                                child: ColoredBox(
                                  color: ink.withValues(alpha: 0.05),
                                ),
                              ),
                              PositionedDirectional(
                                start: 0,
                                top: 3,
                                bottom: 3,
                                width: box.maxWidth * c.amount / most,
                                child: const DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: ZadWorldColors.areaMoney,
                                    borderRadius:
                                        BorderRadiusDirectional.horizontal(
                                          end: Radius.circular(4),
                                        ),
                                  ),
                                ),
                              ),
                              if ((c.prev ?? 0) > 0)
                                PositionedDirectional(
                                  start: (box.maxWidth - 2) * c.prev! / most,
                                  top: 0,
                                  bottom: 0,
                                  width: 2,
                                  child: const ColoredBox(color: ink),
                                ),
                            ],
                          ),
                        ),
                      ),
                      if (_open == c.name)
                        Padding(
                          padding: const EdgeInsets.only(top: ZadSpacing.xs),
                          child: Text(
                            c.places
                                .map(
                                  (p) => p.n > 1
                                      ? l.anPlaceIn(
                                          p.name,
                                          amount(p.amount, cur),
                                          l.anTimes(p.n),
                                        )
                                      : '${p.name} '
                                            '${amount(p.amount, cur)}',
                                )
                                .join(l.anListSep),
                            style: muted,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          if (widget.categories.any((c) => c.prev != null))
            Wrap(
              spacing: ZadSpacing.lg,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Container(
                      width: 16,
                      height: 9,
                      color: ZadWorldColors.areaMoney,
                    ),
                    const SizedBox(width: ZadSpacing.xs),
                    Text(l.anThisPeriod, style: muted),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Container(width: 2, height: 13, color: ink),
                    const SizedBox(width: ZadSpacing.xs),
                    Text(l.anPreviousPeriod, style: muted),
                  ],
                ),
              ],
            ),
        ],
      ),
    );
  }
}
