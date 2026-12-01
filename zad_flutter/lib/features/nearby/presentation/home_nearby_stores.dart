/// The shops-near-you row inside Home's shopping block (ZAD_PLAN ١٠.٨, owner
/// 11/11; picture cards, E19).
///
/// The shops lived only inside «أماكني». Here they are a sideways row of
/// picture cards: OpenStreetMap has no photos, so each card carries its
/// kind's drawing (shop or pill) on a tinted band with a map pin, moving
/// lightly, then the name and how far it is.
///
/// It reads the kept snapshot only. Opening Home never asks for location and
/// never wakes a radio (NearbyController's rule); the list is taken in
/// «أماكني» on a tap, and this row shows what that left.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/components/zad_idle_motion.dart';
import 'package:zad/core/design/components/zad_pressable.dart';
import 'package:zad/core/design/components/zad_shop_motion.dart';
import 'package:zad/core/design/foundation/squircle.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/nearby/data/nearby_repository.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/nearby/domain/nearby.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';

/// How many shops the bar shows.
const int homeNearbyShown = 10;

/// The shops for the bar: both kinds inside the widest radius around the
/// snapshot's point, nearest first, one per name.
List<StoreDistance> homeNearbyStores(NearbySnapshot? snapshot) {
  if (snapshot == null) return const <StoreDistance>[];
  return storesWithin(
    <NearbyStore>[...snapshot.supermarkets, ...snapshot.pharmacies],
    from: snapshot.center,
    radius: NearbyRepository.fetchRadius,
  ).take(homeNearbyShown).toList();
}

/// The row: its title, «أماكني», and a picture card per shop.
class HomeNearbyStores extends ConsumerWidget {
  /// Creates the row.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final stores = homeNearbyStores(
      ref.watch(nearbyRepositoryProvider).cached(),
    );
    void open() => unawaited(ZadScreens.showMyPlaces(context));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            ZadArt.icon(ZadIconArt.pin, size: 20),
            const SizedBox(width: ZadSpacing.sm),
            Expanded(
              child: Text(
                l.shopNearbyTitle,
                style: ZadType.titleSmall.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
              onPressed: open,
              child: Text(l.homeNearbySeeAll),
            ),
          ],
        ),
        if (stores.isEmpty)
          _FindCard(onTap: open)
        else
          SizedBox(
            height: _StoreCard.height,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: stores.length,
              separatorBuilder: (_, _) => const SizedBox(width: ZadSpacing.sm),
              itemBuilder: (_, i) => ZadSlideIn(
                index: i,
                child: _StoreCard(store: stores[i], index: i, onTap: open),
              ),
            ),
          ),
      ],
    );
  }
}

/// No shops kept yet: one line that leads to where they are found.
class _FindCard extends StatelessWidget {
  const new({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: ZadColors.mint50,
    shape: zadSquircle(ZadRadii.cardLarge),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 72),
        child: Padding(
          padding: const EdgeInsets.all(ZadSpacing.lg),
          child: Row(
            children: <Widget>[
              ZadIdle(
                kind: ZadIdleKind.bob,
                child: ZadArt.icon(ZadIconArt.pin, size: 40),
              ),
              const SizedBox(width: ZadSpacing.lg),
              Expanded(
                child: Text(
                  context.l10n.homeNearbyFind,
                  style: ZadType.titleSmall,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// One shop: a tinted band with its drawing, its kind as a chip that pops,
/// its name and how far it is.
class _StoreCard extends StatelessWidget {
  const new({required this.store, required this.index, required this.onTap});

  static const double height = 172;
  static const double _width = 148;
  static const double _band = 88;

  final StoreDistance store;
  final int index;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final pharmacy = store.store.kind == StoreKind.pharmacy;
    final accent = pharmacy
        ? ZadColors.terracottaRust
        : ZadColors.forestEmerald;
    final tint = pharmacy
        ? ZadColors.terracottaRust.withValues(alpha: 0.12)
        : ZadColors.mint100;
    return SizedBox(
      width: _width,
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
                SizedBox(
                  height: _band,
                  child: Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topRight,
                            end: Alignment.bottomLeft,
                            colors: <Color>[tint, ZadColors.mint50],
                          ),
                        ),
                      ),
                      Center(
                        child: ZadIdle(
                          kind: ZadIdleKind.bob,
                          stagger: index,
                          child: ZadArt.icon(
                            pharmacy ? ZadIconArt.pill : ZadIconArt.store,
                            size: 52,
                          ),
                        ),
                      ),
                      PositionedDirectional(
                        top: ZadSpacing.sm,
                        start: ZadSpacing.sm,
                        child: ZadPop(
                          delay: Duration(milliseconds: 260 + 60 * index),
                          child: _Chip(
                            text: pharmacy
                                ? l.shopKindPharmacy
                                : l.shopKindMarket,
                            color: accent,
                          ),
                        ),
                      ),
                      PositionedDirectional(
                        bottom: ZadSpacing.sm,
                        end: ZadSpacing.sm,
                        child: ZadArt.icon(ZadIconArt.pin, size: 20),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(ZadSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        store.store.name.trim(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: ZadType.bodyMedium.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        formatDistance(store.metres),
                        maxLines: 1,
                        style: ZadType.labelSmall.copyWith(
                          color: ZadColors.inkMuted,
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

class _Chip extends StatelessWidget {
  const new({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: ZadColors.surface,
      borderRadius: BorderRadius.circular(ZadRadii.chip),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      child: Text(
        text,
        style: ZadType.labelSmall.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );
}
