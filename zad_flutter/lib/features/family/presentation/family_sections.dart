/// The family's sections: each one a row of the family home's list that opens
/// its own page — the pages themselves, every one the world's own scene over
/// the section's body.
///
/// A section is a page, never a tab: leaving the family while on one closes
/// it, so no page of a family outlives the family.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/family_scene.dart';
import 'package:zad/features/family/presentation/family_tabs.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';
import 'package:zad/shared/worlds/world_scaffold.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// A page of the family. The order is the old tabs' (so a deep link's number
/// keeps its meaning).
enum FamilySection {
  /// المهام.
  tasks(ZadIconArt.tasks),

  /// الأعضاء.
  members(ZadIconArt.family),

  /// البقالة.
  groceries(ZadIconArt.cart),

  /// الأبناء (a parent only).
  kids(ZadIconArt.school),

  /// الأهداف (a parent only).
  goals(ZadIconArt.target);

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
        sisters: true,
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
