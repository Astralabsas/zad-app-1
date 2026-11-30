/// «اختيارات الشيف»: a row of picture cards at the top of the chef screen.
/// Each card is a dish (its photo or its drawing), one line that says why the
/// chef put it first, and what is still missing.
///
/// The recipes and the reasons come from the server's answer and the pantry,
/// trend and profile data already on the phone (`chefPicksProvider`); this
/// only draws them. The photo and the tap are the caller's, so the row does
/// not depend on the screen that owns the recipe sheet.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/foundation/squircle.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/recipes/domain/chef_picks.dart';
import 'package:zad/features/recipes/domain/recipe.dart';

/// The one line that says why [pick] is a pick.
String chefPickReasonText(ZadL10n l, ChefPick pick) {
  final sep = l.listSeparator;
  return switch (pick.reason) {
    ChefPickReason.expiring => l.chefPickExpiring(pick.names.join(sep)),
    ChefPickReason.trendItem => l.chefPickTrendItem(pick.names.first),
    ChefPickReason.trending => l.chefPickTrend,
    ChefPickReason.liked => l.chefPickLiked,
    ChefPickReason.pantry => l.chefPickPantry(pick.names.join(sep)),
    ChefPickReason.plain => l.chefPickDefault,
  };
}

/// The header and the cards.
class ChefPicksRow extends StatelessWidget {
  /// Creates the row.
  const new({
    required this.picks,
    required this.onOpen,
    required this.photoBuilder,
    this.familySize,
    super.key,
  });

  /// What to show, best first.
  final List<ChefPick> picks;

  /// A card was tapped.
  final ValueChanged<Recipe> onOpen;

  /// The dish's picture, filling the card's top.
  final Widget Function(Recipe recipe) photoBuilder;

  /// The household size the customer told زاد, when known.
  final int? familySize;

  static const double _cardWidth = 224;
  static const double _height = 262;

  @override
  Widget build(BuildContext context) {
    if (picks.isEmpty) return const SizedBox.shrink();
    final l = context.l10n;
    return Column(
      key: const ValueKey<String>('chef-picks'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.gutter),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                l.chefPicksTitle,
                style: ZadType.titleSmall.copyWith(color: ZadWorldColors.chef),
              ),
              const SizedBox(height: ZadSpacing.xs),
              Text(
                familySize == null
                    ? l.chefPicksSub
                    : '${l.chefPicksSub} · ${l.chefPicksFamily(familySize!)}',
                style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
              ),
            ],
          ),
        ),
        const SizedBox(height: ZadSpacing.sm),
        SizedBox(
          height: _height,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.gutter),
            itemCount: picks.length,
            separatorBuilder: (_, _) => const SizedBox(width: ZadSpacing.sm),
            itemBuilder: (_, i) => _PickCard(
              pick: picks[i],
              onTap: () => onOpen(picks[i].recipe),
              photo: photoBuilder(picks[i].recipe),
            ),
          ),
        ),
      ],
    );
  }
}

class _PickCard extends StatelessWidget {
  const new({required this.pick, required this.onTap, required this.photo});

  final ChefPick pick;
  final VoidCallback onTap;
  final Widget photo;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final missing = pick.missing;
    final reason = chefPickReasonText(l, pick);
    return SizedBox(
      width: ChefPicksRow._cardWidth,
      child: Semantics(
        button: true,
        label: '${pick.recipe.name}. $reason',
        excludeSemantics: true,
        child: Material(
          color: ZadColors.surface,
          shape: zadSquircle(
            ZadRadii.cardLarge,
            side: BorderSide(
              color: ZadWorldColors.chef.withValues(alpha: 0.18),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                SizedBox(height: 112, child: photo),
                Padding(
                  padding: const EdgeInsets.all(ZadSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        reason,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: ZadType.labelMedium.copyWith(
                          color: ZadWorldColors.chef,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: ZadSpacing.xs),
                      Text(
                        pick.recipe.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: ZadType.titleSmall,
                      ),
                      const SizedBox(height: ZadSpacing.xs),
                      Text(
                        missing.isEmpty
                            ? l.chefComplete
                            : l.chefPickMissing(
                                missing.take(3).join(l.listSeparator),
                              ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: ZadType.labelSmall.copyWith(
                          color: missing.isEmpty
                              ? ZadColors.green700
                              : ZadColors.mustardOchre,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
