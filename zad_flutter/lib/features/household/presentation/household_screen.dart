/// «البيت»: a plain title, one row to choose التسوق / المخزن / الدوا / الأجهزة,
/// the chosen section under it, and one calm «المزيد» list at the bottom.
///
/// One tab with four sections rather than four tabs. The bar already holds
/// four destinations, and the three belong together — a medicine that runs
/// out lands on the same shopping list a carton of milk does. The chef, the
/// prices and the family are no longer chips: they are lines of «المزيد».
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
import 'package:zad/shared/navigation/zad_slots.dart';
import 'package:zad/shared/worlds/world_more_list.dart';
import 'package:zad/shared/worlds/world_scaffold.dart' show ZadPlainWorlds;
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

  /// Sections opened so far. Each one fetches when it first builds, so a
  /// section is built on first visit rather than all at once — opening
  /// the pantry should not also query every medicine's dose history.
  late final Set<HouseholdSection> _opened = <HouseholdSection>{_section};

  void _open(HouseholdSection section) => setState(() {
    _section = section;
    _opened.add(section);
  });

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    // Not for a child account or kids mode.
    final devices = ref.watch(privateSpaceAllowedProvider);
    final shown = devices || _section != HouseholdSection.devices
        ? _section
        : HouseholdSection.pantry;
    // What the page used to carry as chips and as the links strip, once each.
    final more = <ZadMoreRow>[
      for (final w in <ZadWorld>{
        ZadWorld.chef,
        ZadWorld.prices,
        ZadWorld.family,
        ...ZadWorld.inv.feeds,
        ...ZadWorld.shop.feeds,
        ...ZadWorld.ph.feeds,
      }.difference(<ZadWorld>{ZadWorld.inv, ZadWorld.shop, ZadWorld.ph}))
        ?ZadMoreRow.world(w, l),
    ];
    return DecoratedBox(
      decoration: BoxDecoration(gradient: ZadColors.canvas),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        // The pantry carries Kotlin's two FABs itself (InventoryScreen).
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  ZadSpacing.gutter,
                  ZadSpacing.md,
                  ZadSpacing.gutter,
                  ZadSpacing.sm,
                ),
                child: Row(
                  children: <Widget>[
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
                      child: Text(l.householdTitle, style: ZadType.worldTitle),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: ZadSpacing.gutter,
                ),
                child: SegmentedButton<HouseholdSection>(
                  key: const ValueKey<String>('house-sections'),
                  showSelectedIcon: false,
                  style: const ButtonStyle(
                    minimumSize: WidgetStatePropertyAll<Size>(Size(0, 44)),
                    padding: WidgetStatePropertyAll<EdgeInsets>(
                      EdgeInsets.symmetric(horizontal: ZadSpacing.xs),
                    ),
                  ),
                  segments: <ButtonSegment<HouseholdSection>>[
                    for (final (section, label) in <(HouseholdSection, String)>[
                      (HouseholdSection.shopping, l.worldLabelShop),
                      (HouseholdSection.pantry, l.householdPantry),
                      (HouseholdSection.pharmacy, l.houseSegMeds),
                      if (devices) (HouseholdSection.devices, l.smartHomeChip),
                    ])
                      ButtonSegment<HouseholdSection>(
                        value: section,
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(label, maxLines: 1),
                        ),
                      ),
                  ],
                  selected: <HouseholdSection>{shown},
                  onSelectionChanged: (s) => _open(s.first),
                ),
              ),
              const SizedBox(height: ZadSpacing.sm),
              Expanded(
                // A section asks for another in place (the pantry's shortages
                // banner opens «التسوق»).
                child: NotificationListener<OpenHouseholdSection>(
                  onNotification: (n) {
                    _open(n.section);
                    return true;
                  },
                  child: ZadPlainWorlds(
                    footer: ZadMoreList(rows: more),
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
                              HouseholdSection.recipes =>
                                const SizedBox.shrink(),
                              HouseholdSection.devices =>
                                ZadSlots.smartHomeView(),
                            }
                          else
                            const SizedBox.shrink(),
                      ],
                    ),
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
