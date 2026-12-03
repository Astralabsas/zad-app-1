/// «من أمازون» for lines that name several things at once (the Home critical
/// card, the brief, the family's stock, nearby): each name beside its own
/// [AmazonBuyChip], then the affiliate disclosure.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/shared/affiliate/domain/buy_item.dart';
import 'package:zad/shared/affiliate/presentation/amazon_buy_chip.dart';
import 'package:zad/shared/inventory/domain/pantry_categories.dart';

/// The rows. Draws nothing when chips are not allowed (kids, broke mode) or
/// no item is one Amazon sells.
class AmazonNamedBuys extends ConsumerWidget {
  /// Creates them for at most [max] of [items].
  const new({
    required this.items,
    required this.sourceScreen,
    this.max = 3,
    super.key,
  });

  /// The things, most urgent first.
  final List<BuyItem> items;

  /// Recorded with the click.
  final String sourceScreen;

  /// The most rows drawn.
  final int max;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(amazonChipsAllowedProvider)) return const SizedBox.shrink();
    final seen = <String>{};
    final shown = <(String, String)>[];
    for (final i in items) {
      final name = i.name.trim();
      if (name.isEmpty || !seen.add(name)) continue;
      final category = pantryCategoryOf(i.category, name);
      if (kAmazonFreshCategories.contains(category)) continue;
      shown.add((name, category));
      if (shown.length == max) break;
    }
    if (shown.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Wrap(
          spacing: ZadSpacing.md,
          runSpacing: ZadSpacing.xs,
          children: <Widget>[
            for (final (name, category) in shown)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Flexible(child: Text(name, style: ZadType.labelMedium)),
                  const SizedBox(width: ZadSpacing.xs),
                  AmazonBuyChip(
                    itemName: name,
                    category: category,
                    sourceScreen: sourceScreen,
                  ),
                ],
              ),
          ],
        ),
        const AmazonChipsNote(),
      ],
    );
  }
}
