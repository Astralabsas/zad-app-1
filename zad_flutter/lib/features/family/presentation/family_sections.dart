/// The family's sections: each one a drawn tile on the family home that opens
/// its own page, with a small number when there is one to show — and the
/// pages themselves, every one the world's own scene over the section's body.
///
/// A section is a page, never a tab: leaving the family while on one closes
/// it, so no page of a family outlives the family.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/components/zad_shop_motion.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/family_report_share.dart';
import 'package:zad/features/family/presentation/family_scene.dart';
import 'package:zad/features/family/presentation/family_tabs.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';
import 'package:zad/shared/worlds/world_card.dart';
import 'package:zad/shared/worlds/world_scaffold.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// A page of the family. The order is the old tabs' (so a deep link's number
/// keeps its meaning).
enum FamilySection {
  /// المهام.
  tasks(ZadIconArt.star),

  /// الأعضاء.
  members(ZadIconArt.family),

  /// البقالة.
  groceries(ZadIconArt.cart),

  /// الأبناء (a parent only).
  kids(ZadIconArt.school),

  /// الأهداف (a parent only).
  goals(ZadIconArt.seed);

  new(this.art);

  /// The tile's drawing.
  final ZadIconArt art;

  /// The name shown on the tile and as the page's title.
  String label(ZadL10n l) => switch (this) {
    tasks => l.familyTabTasks,
    members => l.familyTabMembers,
    groceries => l.familyTabGroceries,
    kids => l.familyTabKids,
    goals => l.familyTabGoals,
  };

  /// Whether only a parent sees it.
  bool get parentOnly => this == kids || this == goals;
}

/// Opens [section] as its own page.
Future<void> showFamilySection(
  BuildContext context,
  FamilySection section, {
  required bool showFinancials,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute<void>(
    builder: (_) =>
        FamilySectionScreen(section: section, showFinancials: showFinancials),
  ),
);

/// One tile: its drawing, its name, and a number when there is one.
class _Tile extends StatelessWidget {
  const new({
    required this.art,
    required this.label,
    required this.onTap,
    this.count,
  });

  final ZadIconArt art;
  final String label;
  final int? count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ZadWorldCard(
    onTap: onTap,
    child: Stack(
      children: <Widget>[
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 56,
                height: 56,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: ZadWorldColors.family.withValues(alpha: 0.10),
                ),
                child: ZadArt.icon(art, size: 36),
              ),
              const SizedBox(height: ZadSpacing.sm),
              Text(
                label,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: ZadType.labelLarge.copyWith(fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
        if (count != null && count! > 0)
          PositionedDirectional(
            top: 0,
            end: 0,
            child: Container(
              constraints: const BoxConstraints(minWidth: 22),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: const BoxDecoration(
                color: ZadWorldColors.family,
                borderRadius: BorderRadius.all(Radius.circular(11)),
              ),
              child: Text(
                '$count',
                textAlign: TextAlign.center,
                style: ZadType.labelSmall.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// The grid of tiles: the sections, then a parent's other places (savings,
/// achievements, the tasbiha garden).
class FamilySectionTiles extends ConsumerWidget {
  /// Creates the grid.
  const new({
    required this.family,
    required this.isParent,
    required this.showFinancials,
    super.key,
  });

  /// The family.
  final Family family;

  /// Whether the viewer is a parent (not in kids mode).
  final bool isParent;

  /// Whether money is shown.
  final bool showFinancials;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final life = ref.watch(familyLifeControllerProvider);
    final counts = <FamilySection, int>{
      FamilySection.tasks: life.chores.where((c) => !c.isCompleted).length,
      FamilySection.members: family.members.length,
      FamilySection.groceries: life.groceries
          .where((g) => !g.isPurchased)
          .length,
      FamilySection.kids: family.members
          .where((m) => m.role == FamilyRole.child)
          .length,
    };
    final tiles = <Widget>[
      for (final s in FamilySection.values)
        if (!s.parentOnly || isParent)
          _Tile(
            art: s.art,
            label: s.label(l),
            count: counts[s],
            onTap: () => unawaited(
              showFamilySection(context, s, showFinancials: showFinancials),
            ),
          ),
      if (isParent)
        _Tile(
          art: ZadIconArt.star,
          label: l.familyReportTile,
          onTap: () => unawaited(shareFamilyReport(ref, family)),
        ),
      if (showFinancials) ...<Widget>[
        _Tile(
          art: ZadIconArt.jar,
          label: l.familyToolSavings,
          onTap: () => unawaited(ZadScreens.showFamilySavingsScreen(context)),
        ),
        _Tile(
          art: ZadIconArt.crown,
          label: l.familyToolAchievements,
          onTap: () => unawaited(ZadScreens.showAchievementsScreen(context)),
        ),
        _Tile(
          art: ZadIconArt.beads,
          label: l.familyToolTasbiha,
          onTap: () => unawaited(ZadScreens.showTasbihaScreen(context)),
        ),
      ],
    ];
    final scale = (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(
      1.0,
      1.6,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ZadSpacing.gutter,
        ZadSpacing.lg,
        ZadSpacing.gutter,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            l.familySectionsTitle,
            style: ZadType.titleMedium.copyWith(color: ZadColors.ink),
          ),
          const SizedBox(height: ZadSpacing.md),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            mainAxisSpacing: ZadSpacing.md,
            crossAxisSpacing: ZadSpacing.md,
            mainAxisExtent: 120 + 28 * (scale - 1),
            children: <Widget>[
              for (final (i, t) in tiles.indexed)
                ZadSlideIn(index: i, child: t),
            ],
          ),
        ],
      ),
    );
  }
}

/// One section's page.
class FamilySectionScreen extends ConsumerWidget {
  /// Creates the page.
  const new({required this.section, required this.showFinancials, super.key});

  /// Which section.
  final FamilySection section;

  /// Whether money is shown.
  final bool showFinancials;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(familyControllerProvider);
    // Leaving or deleting the family closes the page it was done from.
    ref.listen<bool>(familyControllerProvider.select((v) => v.family != null), (
      _,
      inFamily,
    ) {
      if (!inFamily) Navigator.of(context).maybePop();
    });
    final family = view.family;
    if (family == null) return const SizedBox.shrink();
    final l = context.l10n;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ZadWorldScaffold(
        world: ZadWorld.family,
        eyebrow: l.worldLabelFamily,
        title: section.label(l),
        scene: (loop) => FamilyWorldScene(loop, members: family.members.length),
        zado: const ZadWorldZado(left: 30, top: 52, size: 140),
        onRefresh: section == FamilySection.members
            ? ref.read(familyControllerProvider.notifier).refresh
            : ref.read(familyLifeControllerProvider.notifier).refresh,
        slivers: <Widget>[
          switch (section) {
            FamilySection.tasks => FamilyTasksTab(
              family: family,
              isAdmin: view.isAdmin,
              showFinancials: showFinancials,
            ),
            FamilySection.members => FamilyMembersTab(
              family: family,
              view: view,
              showFinancials: showFinancials,
            ),
            FamilySection.groceries => const FamilyGroceriesTab(),
            FamilySection.kids => FamilyKidsTab(family: family),
            FamilySection.goals => FamilyGoalsTab(family: family),
          },
        ],
      ),
    );
  }
}
