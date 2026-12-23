/// The household: pantry, shopping list, pharmacy, recipes.
///
/// One tab with four sections rather than four tabs. The bar already holds
/// four destinations, and the three belong together — a medicine that runs
/// out lands on the same shopping list a carton of milk does.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/navigation/destinations.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/navigation/zad_slots.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/presentation/house_home_strips.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// Opens the household on [section], as its own page — how Home's glance
/// cards and the knowledge map reach one section directly.
///
/// The chef is not a section: it opens as a page of its own ([showChefPage]),
/// so every way in (the chip, Home, the agent, the world links) lands on the
/// same independent page.
Future<void> showHouseholdSection(
  BuildContext context,
  HouseholdSection section,
) => section == HouseholdSection.recipes
    ? showChefPage(context)
    : Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => HouseholdScreen(initialSection: section),
        ),
      );

/// Opens شيف زاد as its own page, with its own back button.
Future<void> showChefPage(BuildContext context) =>
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          backgroundColor: Colors.transparent,
          body: DecoratedBox(
            decoration: BoxDecoration(gradient: ZadColors.canvas),
            child: SafeArea(bottom: false, child: ZadSlots.recipesView()),
          ),
        ),
      ),
    );

/// The household screen.
class HouseholdScreen extends ConsumerStatefulWidget {
  /// Creates the screen, open on [initialSection].
  const new({
    this.initialSection = HouseholdSection.pantry,
    this.embedded = false,
    super.key,
  });

  /// Shown as the shell's المخزون tab, under the shell's own header — so
  /// without an app bar of its own, as Kotlin's inventory route has none.
  final bool embedded;

  /// The section showing first — the pantry in the tab; another one when a
  /// screen elsewhere (the knowledge map) opens the household on it.
  final HouseholdSection initialSection;

  @override
  ConsumerState<HouseholdScreen> createState() => _HouseholdScreenState();
}

class _HouseholdScreenState extends ConsumerState<HouseholdScreen> {
  // The chef has a page of its own, never a body in this stack.
  late HouseholdSection _section =
      widget.initialSection == HouseholdSection.recipes
      ? HouseholdSection.pantry
      : widget.initialSection;

  // One key per chip, so the chosen one can be scrolled into view: on a
  // narrow phone the row is wider than the screen and the last chip (the
  // chef) sat past the edge, out of sight.
  final Map<HouseholdSection, GlobalKey> _chipKeys =
      <HouseholdSection, GlobalKey>{
        for (final s in HouseholdSection.values) s: GlobalKey(),
      };

  @override
  void initState() {
    super.initState();
    _revealChip();
  }

  void _revealChip() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final ctx = _chipKeys[_section]?.currentContext;
    if (!mounted || ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      alignment: 0.5,
      duration: (MediaQuery.maybeDisableAnimationsOf(context) ?? false)
          ? Duration.zero
          : const Duration(milliseconds: 250),
    );
  });

  /// Sections opened so far. Each one fetches when it first builds, so a
  /// section is built on first visit rather than all at once — opening
  /// the pantry should not also query every medicine's dose history.
  late final Set<HouseholdSection> _opened = <HouseholdSection>{_section};

  void _open(HouseholdSection section) {
    setState(() {
      _section = section;
      _opened.add(section);
    });
    _revealChip();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    Widget sectionChip(
      HouseholdSection section,
      ZadWorld world,
      String label,
    ) => Padding(
      key: _chipKeys[section],
      padding: const EdgeInsetsDirectional.only(end: ZadSpacing.sm),
      child: ChoiceChip(
        avatar: ZadArt.icon(world.art, size: 20),
        label: Text(label, maxLines: 1, softWrap: false),
        selected: _section == section,
        showCheckmark: false,
        selectedColor: world.color.withValues(alpha: 0.18),
        side: BorderSide(
          color: _section == section ? world.color : ZadColors.hairline,
          width: 1.5,
        ),
        labelStyle: ZadType.labelLarge.copyWith(
          color: _section == section ? world.color : ZadColors.slate,
          fontWeight: FontWeight.w800,
        ),
        shape: const StadiumBorder(),
        onSelected: (_) => _open(section),
      ),
    );
    Widget actionChip(ZadWorld world, String label, OpenScreen open) => Padding(
      padding: const EdgeInsetsDirectional.only(end: ZadSpacing.sm),
      child: ActionChip(
        avatar: ZadArt.icon(world.art, size: 20),
        label: Text(label, maxLines: 1, softWrap: false),
        labelStyle: ZadType.labelLarge.copyWith(
          color: world.color,
          fontWeight: FontWeight.w800,
        ),
        side: BorderSide(color: world.color, width: 1.5),
        backgroundColor: ZadColors.surface,
        shape: const StadiumBorder(),
        onPressed: () => unawaited(open(context)),
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(gradient: ZadColors.canvas),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        // The pantry carries Kotlin's two FABs itself (InventoryScreen).
        body: SafeArea(
          bottom: false,
          child: Column(
            children: <Widget>[
              // No scene here: each section paints its own and scrolls it
              // away, and a second fixed one on top of it pushed the content
              // off a small phone (owner, 2026-12-02).
              const HouseViewStrip(),
              // The four sections are worlds of their own (each paints its
              // own scene and title), so this is only the way between them:
              // a chip in each world's colour, then the two worlds the
              // household feeds that used to sit in the app bar.
              SizedBox(
                height: 56,
                child: Row(
                  children: <Widget>[
                    // Beside the chips, not among them: the chosen chip is
                    // scrolled into view and took the way back off the edge.
                    if (!widget.embedded)
                      IconButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        tooltip: l.worldBack,
                        icon: const Icon(Icons.arrow_back_ios_new_rounded),
                        style: IconButton.styleFrom(
                          minimumSize: const Size(44, 44),
                          foregroundColor: ZadColors.ink,
                        ),
                      ),
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(
                          horizontal: ZadSpacing.sm,
                          vertical: ZadSpacing.xs,
                        ),
                        child: Row(
                          children: <Widget>[
                            // The chef sits right after the pantry: past the
                            // third chip on a 360dp phone it was off the edge.
                            sectionChip(
                              HouseholdSection.pantry,
                              ZadWorld.inv,
                              l.worldLabelInv,
                            ),
                            actionChip(
                              ZadWorld.chef,
                              l.worldLabelChef,
                              showChefPage,
                            ),
                            sectionChip(
                              HouseholdSection.shopping,
                              ZadWorld.shop,
                              l.worldLabelShop,
                            ),
                            sectionChip(
                              HouseholdSection.pharmacy,
                              ZadWorld.ph,
                              l.worldLabelPh,
                            ),
                            // Not for a child account or kids mode.
                            if (ref.watch(privateSpaceAllowedProvider))
                              sectionChip(
                                HouseholdSection.devices,
                                ZadWorld.home,
                                l.smartHomeChip,
                              ),
                            actionChip(
                              ZadWorld.prices,
                              l.householdPrices,
                              ZadScreens.showPricesScreen,
                            ),
                            actionChip(
                              ZadWorld.family,
                              l.worldLabelFamily,
                              (c) => ZadScreens.showFamilyScreen(c),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                // A section asks for another in place (the pantry's shortages
                // banner opens «التسوق»).
                child: NotificationListener<OpenHouseholdSection>(
                  onNotification: (n) {
                    setState(() {
                      _section = n.section;
                      _opened.add(n.section);
                    });
                    return true;
                  },
                  // IndexedStack, as the shell does: switching sections must
                  // not throw away a scrolled list or re-read Hive.
                  child: IndexedStack(
                    index: _section.index,
                    children: <Widget>[
                      for (final section in HouseholdSection.values)
                        if (_opened.contains(section))
                          switch (section) {
                            HouseholdSection.pantry => ZadSlots.pantryView(),
                            HouseholdSection.shopping =>
                              ZadSlots.shoppingListView(),
                            HouseholdSection.pharmacy =>
                              ZadSlots.pharmacyView(),
                            HouseholdSection.recipes => const SizedBox.shrink(),
                            HouseholdSection.devices =>
                              ZadSlots.smartHomeView(),
                          }
                        else
                          const SizedBox.shrink(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
