/// «مجموع الأصناف مش زي الإجمالي»: the customer picks which figure is right,
/// or takes the picture again, once.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';

/// The question.
class ReceiptMismatchCard extends StatelessWidget {
  /// Creates it.
  const new({
    required this.printed,
    required this.sum,
    required this.chosen,
    required this.money,
    required this.onChoose,
    this.onRetake,
    super.key,
  });

  /// The total as read.
  final double printed;

  /// What the lines add up to.
  final double sum;

  /// The figure about to be recorded.
  final double? chosen;

  /// How a figure is written.
  final String Function(double) money;

  /// The customer's pick.
  final ValueChanged<double> onChoose;

  /// Take the picture again; null once that was done.
  final VoidCallback? onRetake;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: ZadColors.mustardOchre.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(ZadRadii.card),
      ),
      child: Padding(
        padding: const EdgeInsets.all(ZadSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              l.scanMismatch(money(sum), money(printed)),
              style: ZadType.bodySmall,
            ),
            const SizedBox(height: ZadSpacing.sm),
            Wrap(
              spacing: ZadSpacing.sm,
              children: <Widget>[
                ChoiceChip(
                  label: Text(l.scanMismatchPrinted(money(printed))),
                  selected: chosen == printed,
                  onSelected: (_) => onChoose(printed),
                ),
                ChoiceChip(
                  label: Text(l.scanMismatchSum(money(sum))),
                  selected: chosen == sum,
                  onSelected: (_) => onChoose(sum),
                ),
                if (onRetake != null)
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(44, 44),
                    ),
                    onPressed: onRetake,
                    child: Text(l.scanMismatchRetake),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
