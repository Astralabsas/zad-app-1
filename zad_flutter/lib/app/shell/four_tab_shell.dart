/// The four-tab layout (plan 5.2a): النهارده، العيلة، البيت، الفلوس, with a
/// raised زاد button in the middle that opens the chat, and the account
/// behind the header's avatar. Drawn by `ZadShell` in place of its old tab
/// stack and bottom bar when `newNavEnabledProvider` is on; nothing here
/// owns navigation state, so the tab logic, deep links and back handling
/// stay the shell's.
library;

import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:zad/app/shell/four_tab_map.dart';
import 'package:zad/app/shell/zad_tour.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/budget/presentation/finances_screen.dart';
import 'package:zad/features/household/presentation/household_screen.dart';
import 'package:zad/shared/companion/presentation/companion_pet.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/navigation/zad_slots.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';
import 'package:zad/shared/worlds/art/art.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// Opens [world] through the one world-to-screen wiring; a world with no
/// screen does nothing.
Future<void> openWorld(BuildContext context, ZadWorld world) async {
  final open = ZadScreens.worldScreen(world);
  if (open != null) await open(context);
}

/// The tab bodies: the home screen, then each place's own screen, built on
/// its first visit and then kept.
class ZadFourTabBody extends StatelessWidget {
  /// Creates the body.
  const new({
    required this.current,
    required this.opened,
    required this.home,
    super.key,
  });

  /// The tab showing.
  final ZadNavDestination current;

  /// The tabs visited so far.
  final Set<ZadNavDestination> opened;

  /// The home screen.
  final Widget home;

  @override
  Widget build(BuildContext context) => IndexedStack(
    index: fourTabOrder.indexOf(current),
    children: <Widget>[
      for (final tab in fourTabOrder)
        if (tab != ZadNavDestination.home &&
            tab != current &&
            !opened.contains(tab))
          const SizedBox.shrink()
        else
          switch (tab) {
            ZadNavDestination.home => home,
            ZadNavDestination.family => ZadSlots.familyScreen(),
            ZadNavDestination.inventory => const HouseholdScreen(
              embedded: true,
            ),
            ZadNavDestination.money => const FinancesScreen(embedded: true),
          },
    ],
  );
}

ZadIconArt _icon(ZadNavDestination tab) => switch (tab) {
  ZadNavDestination.home => ZadIconArt.sun,
  ZadNavDestination.family => ZadIconArt.family,
  ZadNavDestination.inventory => ZadIconArt.house,
  ZadNavDestination.money => ZadIconArt.coin,
};

/// The floating bar: two tabs, the raised زاد button, two tabs. It draws
/// over the page (the shell's Scaffold extends the body behind it), in the
/// look's card, ink and accent.
class ZadFourTabBar extends StatelessWidget {
  /// Creates the bar.
  const new({
    required this.current,
    required this.onNavigate,
    required this.onOpenChat,
    super.key,
  });

  /// The pill's height; زاد stands [_lift] above it.
  static const double pillHeight = 64;
  static const double _lift = 8;

  /// The tab showing.
  final ZadNavDestination current;

  /// A tab was tapped.
  final ValueChanged<ZadNavDestination> onNavigate;

  /// The centre button: the existing chat.
  final VoidCallback onOpenChat;

  Widget _tab(BuildContext context, ZadNavDestination tab) {
    final scheme = Theme.of(context).colorScheme;
    final selected = tab == current;
    return Expanded(
      // The guided tour's anchor.
      key: switch (tab) {
        ZadNavDestination.home => ZadTourKeys.home,
        ZadNavDestination.family => ZadTourKeys.family,
        ZadNavDestination.inventory => ZadTourKeys.house,
        ZadNavDestination.money => ZadTourKeys.menu,
      },
      child: InkWell(
        key: ValueKey<String>('tab-${tab.name}'),
        customBorder: const StadiumBorder(),
        onTap: () => onNavigate(tab),
        child: SizedBox(
          height: 56,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              // Every picture keeps its colours; the pill marks this tab.
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: selected ? scheme.primaryContainer : null,
                  shape: const StadiumBorder(),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 2,
                  ),
                  child: ZadArt.icon(_icon(tab), size: 26),
                ),
              ),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    fourTabLabel(tab, context.l10n),
                    style: TextStyle(
                      color: selected
                          ? scheme.primary
                          : scheme.onSurfaceVariant,
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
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

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    const radius = BorderRadius.all(Radius.circular(pillHeight / 2));
    // Under 360 the pet's lane leaves the tabs little: the margins give way.
    final narrow = MediaQuery.sizeOf(context).width < 360;
    return SafeArea(
      top: false,
      child: Padding(
        // The end side is Zado's: he rests beside the pill, not over the page.
        padding: EdgeInsetsDirectional.fromSTEB(
          narrow ? 4 : 12,
          0,
          CompanionFloatingPet.laneBox,
          8,
        ),
        child: SizedBox(
          height: pillHeight + _lift,
          child: Stack(
            alignment: Alignment.topCenter,
            children: <Widget>[
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: pillHeight,
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    borderRadius: radius,
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: Color(0x33000000),
                        blurRadius: 30,
                        offset: Offset(0, 10),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: radius,
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                      child: Material(
                        key: const ValueKey<String>('four-tab-pill'),
                        color: theme.colorScheme.surface.withValues(alpha: .92),
                        shape: RoundedRectangleBorder(
                          borderRadius: radius,
                          // Luxe: the design's gold hairline.
                          side: dark
                              ? BorderSide(
                                  color: theme.colorScheme.primary.withValues(
                                    alpha: .2,
                                  ),
                                )
                              : BorderSide.none,
                        ),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: narrow ? 2 : 10,
                          ),
                          // The pill has one height: past this size the four
                          // names touch each other and the pill's ends.
                          child: MediaQuery.withClampedTextScaling(
                            maxScaleFactor: 1.15,
                            child: Row(
                              children: <Widget>[
                                _tab(context, fourTabOrder[0]),
                                _tab(context, fourTabOrder[1]),
                                SizedBox(width: narrow ? 66 : 68),
                                _tab(context, fourTabOrder[2]),
                                _tab(context, fourTabOrder[3]),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Semantics(
                key: ZadTourKeys.mic,
                button: true,
                label: l.navFourAskZad,
                onTap: onOpenChat,
                // One name for the button, not Zado's mood read after it.
                excludeSemantics: true,
                child: CompanionOrb(
                  key: const ValueKey<String>('four-tab-centre'),
                  size: 66,
                  onTap: onOpenChat,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
