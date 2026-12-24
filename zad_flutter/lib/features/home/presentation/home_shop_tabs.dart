/// Home's one shopping section: أمازون، شي إن، عروض جنبك، ترند, a tab each
/// (owner, 2026-12-23: four separate bars made the page a maze).
///
/// A tab is there only when it has something behind it; the page under it is
/// the bar that used to stand on its own. Nothing for a child account.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/home/presentation/home_amazon_strip.dart';
import 'package:zad/features/home/presentation/home_picks_strip.dart';
import 'package:zad/features/home/presentation/home_shein_strip.dart';
import 'package:zad/features/home/presentation/home_shop_block.dart';
import 'package:zad/shared/affiliate/data/affiliate_repository.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/modes/application/modes_controller.dart';
import 'package:zad/shared/navigation/zad_slots.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';
import 'package:zad/shared/worlds/world_tabs.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// The section.
class HomeShopTabs extends ConsumerStatefulWidget {
  /// Creates the section.
  const new({super.key});

  @override
  ConsumerState<HomeShopTabs> createState() => _HomeShopTabsState();
}

class _HomeShopTabsState extends ConsumerState<HomeShopTabs> {
  /// The label the customer picked: a tab that comes late must not move them.
  String? _picked;

  @override
  Widget build(BuildContext context) {
    if (ref.watch(isChildRoleProvider)) return const SizedBox.shrink();
    final l = context.l10n;
    // وضع الطوارئ: no buying suggestions; each bar keeps its own rule too.
    final selling = ref.watch(
      modesControllerProvider.select((v) => v.broke == null),
    );
    final amazon = selling && ref.watch(amazonStoreAvailableProvider);
    final shein =
        selling && (ref.watch(sheinPicksProvider).value?.isNotEmpty ?? false);
    final trend =
        selling && (ref.watch(homePicksProvider).value?.isNotEmpty ?? false);
    final tabs = <({ZadIconArt art, Color color, String label, Widget page})>[
      if (amazon)
        (
          art: ZadIconArt.cart,
          color: ZadWorld.shop.color,
          label: l.affAmazon,
          page: const HomeShopBlock(),
        ),
      if (shein)
        (
          art: ZadIconArt.gift,
          color: ZadWorld.family.color,
          label: l.homeShopTabShein,
          page: const HomeSheinStrip(),
        ),
      (
        art: ZadIconArt.pin,
        color: ZadWorld.inv.color,
        label: l.homeShopTabDeals,
        page: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            ZadSlots.homeDealsCarousel(),
            // With no Amazon tab the shops near you have no other place.
            if (!amazon) const HomeShopBlock(),
          ],
        ),
      ),
      if (trend)
        (
          art: ZadIconArt.flame,
          color: ZadWorld.chef.color,
          label: l.homeShopTabPicks,
          page: const HomePicksStrip(),
        ),
    ];
    var at = tabs.indexWhere((t) => t.label == _picked);
    // Open on Amazon only when the home is short of something: with nothing
    // to order its page is a drawing, and the next one has pictures.
    if (at < 0) at = amazon && amazonNeeds(ref).isEmpty ? 1 : 0;
    return Column(
      key: const ValueKey<String>('home-shop'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ZadWorldTabs(
          tabs: <ZadWorldTab>[
            for (final (i, t) in tabs.indexed)
              ZadWorldTab(
                art: t.art,
                color: t.color,
                label: t.label,
                selected: i == at,
                onTap: () => setState(() => _picked = t.label),
              ),
          ],
        ),
        const SizedBox(height: ZadSpacing.md),
        tabs[at].page,
      ],
    );
  }
}
