/// Budget summary card widget for Zad home screen.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/zad_look.dart';

/// A card displaying budget state, progress, key figures, and quick actions.
class ZadBudgetCard extends StatelessWidget {
  /// Creates a budget card with look tokens and budget parameters.
  const new({
    required this.tokens,
    required this.title,
    required this.amount,
    required this.currency,
    required this.spentShare,
    required this.todayShare,
    required this.todayLabel,
    required this.figures,
    required this.primaryLabel,
    required this.onPrimary,
    required this.secondaryLabel,
    required this.onSecondary,
    required this.editLabel,
    required this.onEdit,
    this.onTap,
    super.key,
  });

  /// Design tokens for styling the card.
  final ZadLookTokens tokens;

  /// The title shown at the top of the card.
  final String title;

  /// The formatted budget amount string.
  final String amount;

  /// The currency symbol or label.
  final String currency;

  /// The proportion of spent budget from 0.0 to 1.0.
  final double spentShare;

  /// The progress position marker from 0.0 to 1.0.
  final double todayShare;

  /// The label displayed above the today marker.
  final String todayLabel;

  /// Key-value metric pairs displayed below the progress bar.
  final List<(String label, String value)> figures;

  /// The label for the primary action button.
  final String primaryLabel;

  /// Callback triggered when the primary button is tapped.
  final VoidCallback onPrimary;

  /// The label for the secondary action button.
  final String secondaryLabel;

  /// Callback triggered when the secondary button is tapped.
  final VoidCallback onSecondary;

  /// What the pencil does, for a screen reader.
  final String editLabel;

  /// The pencil beside the title: change the budget from the card itself.
  final VoidCallback onEdit;

  /// Optional callback triggered when tapping the card.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final clampedSpent = spentShare.clamp(0.0, 1.0);
    final clampedToday = todayShare.clamp(0.0, 1.0);

    return Semantics(
      container: true,
      label: '$title $amount $currency',
      child: GestureDetector(
        key: const ValueKey('budget-card'),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            gradient: tokens.budgetFill,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        color: tokens.budgetInk.withValues(alpha: 0.88),
                      ),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey<String>('budget-edit'),
                    onPressed: onEdit,
                    tooltip: editLabel,
                    style: IconButton.styleFrom(
                      foregroundColor: tokens.budgetInk,
                      backgroundColor: tokens.budgetInk.withValues(alpha: 0.10),
                    ),
                    icon: const Icon(Icons.edit_rounded, size: 20),
                  ),
                ],
              ),
              Text.rich(
                key: const ValueKey<String>('budget-amount'),
                TextSpan(
                  children: [
                    TextSpan(
                      text: amount,
                      style: TextStyle(
                        fontSize: 43,
                        fontWeight: FontWeight.w900,
                        color: tokens.budgetInk,
                      ),
                    ),
                    const TextSpan(text: ' '),
                    TextSpan(
                      text: currency,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: tokens.budgetInk,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final markerStart = clampedToday * width;

                  return SizedBox(
                    height: 44,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        PositionedDirectional(
                          start: 0,
                          end: 0,
                          bottom: 5,
                          height: 12,
                          child: Container(
                            decoration: BoxDecoration(
                              color: tokens.budgetInk.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: FractionallySizedBox(
                              key: const ValueKey('budget-fill'),
                              alignment: AlignmentDirectional.centerStart,
                              widthFactor: clampedSpent,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: tokens.budgetBar,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                            ),
                          ),
                        ),
                        PositionedDirectional(
                          start: markerStart,
                          bottom: 0,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                todayLabel,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: tokens.budgetInk,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Container(
                                width: 3,
                                height: 22,
                                decoration: BoxDecoration(
                                  color: tokens.budgetInk,
                                  borderRadius: BorderRadius.circular(1.5),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),
              // Wrap: with big text the figures stack instead of overflowing.
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 16,
                runSpacing: 12,
                children: figures.indexed.map((entry) {
                  final (index, figure) = entry;
                  return Column(
                    key: ValueKey<String>('budget-figure-$index'),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        figure.$1,
                        style: TextStyle(fontSize: 14, color: tokens.budgetInk),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        figure.$2,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: tokens.budgetInk,
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
              // IntrinsicHeight keeps both actions equal height while growing
              // vertically with large text instead of clipping at 46dp.
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: TextButton(
                        key: const ValueKey('budget-primary'),
                        onPressed: onPrimary,
                        style: TextButton.styleFrom(
                          backgroundColor: tokens.budgetButton,
                          foregroundColor: tokens.budgetButtonInk,
                          shape: const StadiumBorder(),
                          minimumSize: const Size.fromHeight(46),
                        ),
                        child: Text(
                          primaryLabel,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextButton(
                        key: const ValueKey('budget-secondary'),
                        onPressed: onSecondary,
                        style: TextButton.styleFrom(
                          backgroundColor: tokens.budgetInk.withValues(
                            alpha: 0.10,
                          ),
                          foregroundColor: tokens.budgetInk,
                          shape: const StadiumBorder(),
                          minimumSize: const Size.fromHeight(46),
                        ),
                        child: Text(
                          secondaryLabel,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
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
