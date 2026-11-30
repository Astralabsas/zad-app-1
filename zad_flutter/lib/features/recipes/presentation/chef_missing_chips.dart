/// What a recipe takes, as pictures and chips: «من عندك» with each pantry
/// item's photo, and «ناقصك» as chips — a tap puts that one on the shopping
/// list, and the pill beside it opens the tagged Amazon search.
///
/// The names are the recipe's own (the server's lists). Adding goes through
/// the existing shopping controller, which names the line the way the home
/// does and refuses a second open line of the same item.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/affiliate/presentation/amazon_buy_chip.dart';
import 'package:zad/shared/inventory/application/shopping_controller.dart';
import 'package:zad/shared/inventory/domain/receipt_intake.dart';
import 'package:zad/shared/inventory/presentation/item_photo.dart';

/// Where the Amazon clicks from this screen are recorded.
const String kChefSourceScreen = 'chef';

/// The pantry items the recipe uses, each with its photo.
class ChefHaveChips extends StatelessWidget {
  /// Creates the list.
  const new({required this.names, super.key});

  /// The recipe's `used` list.
  final List<String> names;

  @override
  Widget build(BuildContext context) {
    if (names.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(bottom: ZadSpacing.sm),
          child: Text(context.l10n.chefHaveHeading, style: ZadType.titleSmall),
        ),
        Wrap(
          spacing: ZadSpacing.sm,
          runSpacing: ZadSpacing.sm,
          children: <Widget>[
            for (final name in names)
              DecoratedBox(
                key: ValueKey<String>('chef-have-$name'),
                decoration: BoxDecoration(
                  color: ZadColors.green700.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(ZadRadii.chip),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    ClipRRect(
                      borderRadius: const BorderRadiusDirectional.horizontal(
                        start: Radius.circular(ZadRadii.chip),
                      ),
                      child: ZadItemPhoto(name, width: 44, height: 44),
                    ),
                    const SizedBox(width: ZadSpacing.sm),
                    Text(name, style: ZadType.labelMedium),
                    const SizedBox(width: ZadSpacing.md),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// «ناقصك»: the missing ingredients as chips.
class ChefMissingChips extends ConsumerWidget {
  /// Creates the chips.
  const new({required this.names, super.key});

  /// The recipe's `missing` list.
  final List<String> names;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (names.isEmpty) return const SizedBox.shrink();
    final l = context.l10n;
    final listed = ref.watch(
      shoppingControllerProvider.select(
        (v) => <String>[
          for (final s in v.items)
            if (s.isOutstanding) s.itemName,
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(bottom: ZadSpacing.sm),
          child: Text(l.chefMissingHeading, style: ZadType.titleSmall),
        ),
        Wrap(
          spacing: ZadSpacing.sm,
          runSpacing: ZadSpacing.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            for (final name in names)
              _MissingChip(
                name: name,
                onList: listed.any((s) => itemNamesMatch(s, name)),
              ),
          ],
        ),
        const AmazonChipsNote(),
      ],
    );
  }
}

class _MissingChip extends ConsumerWidget {
  const new({required this.name, required this.onList});

  final String name;
  final bool onList;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final color = onList ? ZadColors.green700 : ZadColors.mustardOchre;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Semantics(
          button: true,
          label: onList ? l.chefChipAdded(name) : l.chefChipAdd(name),
          excludeSemantics: true,
          child: Material(
            color: color.withValues(alpha: 0.12),
            shape: const StadiumBorder(),
            child: InkWell(
              key: ValueKey<String>('chef-missing-$name'),
              customBorder: const StadiumBorder(),
              onTap: onList
                  ? null
                  : () {
                      unawaited(
                        ref.read(shoppingControllerProvider.notifier).add(name),
                      );
                      unawaited(HapticFeedback.lightImpact());
                    },
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: ZadSpacing.md,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        onList ? ZadIcons.selected : ZadIcons.add,
                        size: 18,
                        color: color,
                      ),
                      const SizedBox(width: ZadSpacing.xs),
                      Text(
                        name,
                        style: ZadType.labelLarge.copyWith(
                          color: ZadColors.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: ZadSpacing.xs),
        AmazonBuyChip(itemName: name, sourceScreen: kChefSourceScreen),
      ],
    );
  }
}
