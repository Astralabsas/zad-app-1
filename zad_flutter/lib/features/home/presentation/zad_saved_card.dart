/// «وفّرلك» card widget for Zad home screen.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/zad_look.dart';

/// A card showing how much the user saved and the reasons why.
class ZadSavedCard extends StatelessWidget {
  /// Creates a saved card with look tokens and savings details.
  const new({
    required this.tokens,
    required this.title,
    required this.amount,
    required this.currency,
    required this.reasons,
    this.onTap,
    super.key,
  });

  /// Design tokens for styling.
  final ZadLookTokens tokens;

  /// The title of the card, e.g. «زاد وفّرلك».
  final String title;

  /// The formatted savings amount.
  final String amount;

  /// The currency symbol or label.
  final String currency;

  /// List of reasons for savings; only the first 3 are displayed.
  final List<String> reasons;

  /// Optional callback when the card is tapped.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final displayedReasons = reasons.take(3).toList();

    return Semantics(
      label: '$title $amount $currency',
      container: true,
      child: Container(
        key: const ValueKey('saved-card'),
        decoration: BoxDecoration(
          color: tokens.card,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: tokens.line),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(22),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: TextStyle(fontSize: 13, color: tokens.dim),
                  ),
                  const SizedBox(height: 4),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: amount,
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.w800,
                            color: tokens.accent,
                          ),
                        ),
                        const TextSpan(text: ' '),
                        TextSpan(
                          text: currency,
                          style: TextStyle(fontSize: 14, color: tokens.accent),
                        ),
                      ],
                    ),
                  ),
                  if (displayedReasons.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    ...displayedReasons.map(
                      (reason) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          children: [
                            Icon(Icons.check, size: 14, color: tokens.accent),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                reason,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: tokens.ink,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
