/// «اشتري اللي ناقصك»: Home's one shopping block (E19, owner 2026-11-30).
///
/// It replaces the separate Amazon strip and nearby row with one picture-led
/// carousel (SHEIN has its own bar, home_shein_strip.dart):
///
/// - a card per need (`amazonNeeds`: pantry shortages, then the shopping
///   list) with the item's own photo from the server photo path
///   (`ZadItemPhoto`, never a client-side key); a tap opens the account's
///   tagged Amazon search through `openAmazonSearch`, which also records the
///   click as before;
/// - under it the shops near you (the nearby slot), as picture cards too.
///
/// No business logic here: the list and the links come from the providers
/// above. A card whose photo is not there yet shows a shimmer under
/// the art-kit drawing, moving lightly, never a blank. With nothing to show
/// the block is a designed empty state, not a gap.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zad/core/design/components/zad_idle_motion.dart';
import 'package:zad/core/design/components/zad_pressable.dart';
import 'package:zad/core/design/components/zad_shop_motion.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/home/presentation/home_amazon_strip.dart';
import 'package:zad/shared/affiliate/data/affiliate_repository.dart';
import 'package:zad/shared/chat/presentation/shop_plan_button.dart';
import 'package:zad/shared/inventory/data/item_images.dart';
import 'package:zad/shared/inventory/presentation/item_photo.dart';
import 'package:zad/shared/modes/application/modes_controller.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/navigation/zad_slots.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';

/// Where an Amazon click from this block is recorded.
const String kShopBlockSource = 'home_shop';

/// The card's photo area.
const double _photoHeight = 112;

/// The card's width.
const double _cardWidth = 152;

/// The block.
class HomeShopBlock extends ConsumerWidget {
  /// Creates the block.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // وضع الطوارئ: no buying suggestions at all; the shops stay.
    final broke = ref.watch(
      modesControllerProvider.select((v) => v.broke != null),
    );
    if (broke || !ref.watch(amazonStoreAvailableProvider)) {
      return Padding(
        padding: const EdgeInsets.only(bottom: ZadSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (!broke) ...const <Widget>[
              ShopPlanButton(),
              SizedBox(height: ZadSpacing.md),
            ],
            ZadSlots.homeNearbyStores(),
          ],
        ),
      );
    }
    final l = context.l10n;
    final needs = amazonNeeds(ref);
    final photos = ref.watch(itemImagesProvider);
    final credited = needs.any((n) => photos[n.name] != null);
    return Padding(
      padding: const EdgeInsets.only(bottom: ZadSpacing.lg),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: ZadColors.surface,
          borderRadius: BorderRadius.circular(ZadRadii.card),
          border: Border.all(color: ZadColors.outline.withValues(alpha: 0.4)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: ZadSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.lg),
                child: Row(
                  children: <Widget>[
                    ZadIdle(
                      kind: ZadIdleKind.wiggle,
                      child: ZadArt.icon(ZadIconArt.cart, size: 26),
                    ),
                    const SizedBox(width: ZadSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            l.shopTitle,
                            style: ZadType.titleMedium.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            l.shopSub,
                            style: ZadType.bodySmall.copyWith(
                              color: ZadColors.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: ZadSpacing.md),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: ZadSpacing.lg),
                child: ShopPlanButton(),
              ),
              const SizedBox(height: ZadSpacing.md),
              if (needs.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: ZadSpacing.lg),
                  child: _EmptyShop(),
                )
              else
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: ZadSpacing.lg,
                  ),
                  // Cards as tall as the tallest one's content, at any text
                  // size: no fixed row height to overflow.
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        for (var i = 0; i < needs.length; i++) ...<Widget>[
                          if (i > 0) const SizedBox(width: ZadSpacing.sm),
                          ZadSlideIn(
                            index: i,
                            child: _ShopCard(
                              title: needs[i].name,
                              chip: needs[i].reason,
                              chipColor: needs[i].reason == l.amazonOut
                                  ? ZadColors.terracottaRust
                                  : ZadColors.forestEmerald,
                              onTap: () => unawaited(
                                openAmazonSearch(
                                  ref,
                                  needs[i].name,
                                  sourceScreen: kShopBlockSource,
                                ),
                              ),
                              index: i,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              if (credited) const _PhotoCredit(),
              const SizedBox(height: ZadSpacing.md),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.lg),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () =>
                            unawaited(ZadScreens.showAddShoppingSheet(context)),
                        icon: const Icon(ZadIcons.add, size: 18),
                        label: Text(l.commonAdd),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 44),
                          shape: const StadiumBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: ZadSpacing.sm),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => unawaited(
                          openAmazonSearch(
                            ref,
                            '',
                            sourceScreen: kShopBlockSource,
                          ),
                        ),
                        icon: const Icon(ZadIcons.assistant, size: 18),
                        label: Text(l.amazonDeals),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 44),
                          shape: const StadiumBorder(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: ZadSpacing.md),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.lg),
                child: ZadSlots.homeNearbyStores(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pexels asks for a visible link wherever its photos are shown.
class _PhotoCredit extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: TextButton(
      onPressed: () => unawaited(
        launchUrl(
          Uri.parse('https://www.pexels.com'),
          mode: LaunchMode.externalApplication,
        ),
      ),
      style: TextButton.styleFrom(
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.lg),
      ),
      child: Text(
        context.l10n.shopPhotoCredit,
        style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
      ),
    ),
  );
}

/// One card: the picture, a chip that pops, the title, the store, the button.
class _ShopCard extends StatelessWidget {
  const new({
    required this.title,
    required this.chip,
    required this.chipColor,
    required this.onTap,
    required this.index,
  });

  final String title;
  final String chip;
  final Color chipColor;
  final VoidCallback onTap;
  final int index;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final photo = ZadItemPhoto(
      title,
      height: _photoHeight,
      width: _cardWidth,
      placeholder: _PhotoPlace(index: index),
    );
    return SizedBox(
      width: _cardWidth,
      child: ZadPressable(
        onPressed: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: ZadColors.surfaceLow,
            borderRadius: BorderRadius.circular(ZadRadii.card),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(ZadRadii.card),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Stack(
                  children: <Widget>[
                    photo,
                    if (chip.isNotEmpty)
                      PositionedDirectional(
                        top: ZadSpacing.sm,
                        start: ZadSpacing.sm,
                        child: ZadPop(
                          delay: Duration(milliseconds: 260 + 60 * index),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: ZadColors.surface,
                              borderRadius: BorderRadius.circular(
                                ZadRadii.chip,
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              child: Text(
                                chip,
                                style: ZadType.labelSmall.copyWith(
                                  color: chipColor,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    ZadSpacing.md,
                    ZadSpacing.sm,
                    ZadSpacing.md,
                    ZadSpacing.md,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: ZadType.bodyMedium.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        l.amazonName,
                        style: ZadType.labelSmall.copyWith(
                          color: ZadColors.inkMuted,
                        ),
                      ),
                      const SizedBox(height: ZadSpacing.sm),
                      SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: Center(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: ZadColors.mint100,
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: SizedBox(
                              width: double.infinity,
                              height: 44,
                              child: Center(
                                child: Text(
                                  l.shopOrder,
                                  style: ZadType.labelLarge.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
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
      ),
    );
  }
}

/// What a picture's place shows while there is no photo: the shimmer with the
/// cart drawing bobbing on it.
class _PhotoPlace extends StatelessWidget {
  const new({required this.index});

  final int index;

  @override
  Widget build(BuildContext context) => ZadShimmer(
    child: ZadIdle(
      kind: ZadIdleKind.bob,
      stagger: index,
      child: ZadArt.icon(ZadIconArt.cart, size: 48),
    ),
  );
}

/// Nothing to buy and no picks: a drawing, a line, and the way to add.
class _EmptyShop extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: ZadColors.mint50,
        borderRadius: BorderRadius.circular(ZadRadii.card),
      ),
      child: Padding(
        padding: const EdgeInsets.all(ZadSpacing.lg),
        child: Row(
          children: <Widget>[
            ZadIdle(
              kind: ZadIdleKind.bob,
              child: ZadArt.icon(ZadIconArt.cart, size: 56),
            ),
            const SizedBox(width: ZadSpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    l.shopEmptyTitle,
                    style: ZadType.titleSmall.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l.shopEmptyBody,
                    style: ZadType.bodySmall.copyWith(
                      color: ZadColors.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
