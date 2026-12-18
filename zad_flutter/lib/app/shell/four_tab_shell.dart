/// The four-tab layout (plan 5.2a): النهارده، العيلة، البيت، الفلوس, with a
/// raised زاد button in the middle that opens the chat, and the account
/// behind the header's avatar. Drawn by `ZadShell` in place of its old tab
/// stack and bottom bar when `newNavEnabledProvider` is on; nothing here
/// owns navigation state, so the tab logic, deep links and back handling
/// stay the shell's.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:zad/app/shell/four_tab_map.dart';
import 'package:zad/app/shell/zad_bottom_nav_bar.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';
import 'package:zad/shared/worlds/world_group.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// Opens [world] through the one world-to-screen wiring; a world with no
/// screen does nothing.
Future<void> openWorld(BuildContext context, ZadWorld world) async {
  final open = ZadScreens.worldScreen(world);
  if (open != null) await open(context);
}

/// A tab's list of worlds: one row each, opening through [openWorld].
class ZadWorldHub extends StatelessWidget {
  /// Creates the hub of [tab].
  const new({required this.tab, super.key});

  /// Which tab's worlds to list.
  final ZadNavDestination tab;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final worlds = <ZadWorld>[
      for (final w in fourTabWorlds[tab] ?? const <ZadWorld>[])
        if (w != ZadWorld.home) w,
    ];
    return ListView(
      key: ValueKey<String>('hub-${tab.name}'),
      padding: const EdgeInsets.fromLTRB(
        ZadSpacing.gutter,
        ZadSpacing.md,
        ZadSpacing.gutter,
        120,
      ),
      children: <Widget>[
        ZadWorldGroup(
          title: fourTabLabel(tab, l),
          children: <Widget>[
            for (final w in worlds)
              ZadWorldMenuRow(
                key: ValueKey<String>('world-${w.name}'),
                art: w.art,
                color: w.color,
                title: w.label(l),
                onTap: () => openWorld(context, w),
              ),
          ],
        ),
      ],
    );
  }
}

/// The tab bodies. [home] is the existing home screen; the other three are
/// hubs, built on their first visit and then kept.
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
        if (tab == ZadNavDestination.home)
          home
        else if (opened.contains(tab) || tab == current)
          ZadWorldHub(tab: tab)
        else
          const SizedBox.shrink(),
    ],
  );
}

IconData _icon(ZadNavDestination tab) => switch (tab) {
  ZadNavDestination.home => Icons.wb_sunny_rounded,
  ZadNavDestination.family => Icons.family_restroom,
  ZadNavDestination.inventory => Icons.home_rounded,
  ZadNavDestination.money => Icons.account_balance_wallet_rounded,
};

/// The bar: two tabs, the raised زاد button, two tabs.
class ZadFourTabBar extends StatelessWidget {
  /// Creates the bar.
  const new({
    required this.current,
    required this.onNavigate,
    required this.onOpenChat,
    this.onOpenCamera,
    super.key,
  });

  /// The tab showing.
  final ZadNavDestination current;

  /// A tab was tapped.
  final ValueChanged<ZadNavDestination> onNavigate;

  /// The centre button: the existing chat.
  final VoidCallback onOpenChat;

  /// Optional compact camera action beside the centre button.
  final VoidCallback? onOpenCamera;

  Widget _tab(BuildContext context, ZadNavDestination tab) {
    final selected = tab == current;
    final color = selected ? ZadColors.green700 : ZadColors.inkMuted;
    return Expanded(
      child: InkWell(
        key: ValueKey<String>('tab-${tab.name}'),
        onTap: () => onNavigate(tab),
        child: SizedBox(
          height: 64,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(_icon(tab), color: color, size: 24),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  fourTabLabel(tab, context.l10n),
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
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
    final hasCamera = onOpenCamera != null;
    return SafeArea(
      top: false,
      child: SizedBox(
        height: 84,
        child: Stack(
          alignment: Alignment.bottomCenter,
          clipBehavior: Clip.none,
          children: <Widget>[
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 64,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border(
                    top: BorderSide(
                      color: ZadColors.inkMuted.withValues(alpha: 0.2),
                    ),
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    _tab(context, fourTabOrder[0]),
                    _tab(context, fourTabOrder[1]),
                    SizedBox(width: hasCamera ? 116 : 76),
                    _tab(context, fourTabOrder[2]),
                    _tab(context, fourTabOrder[3]),
                  ],
                ),
              ),
            ),
            Positioned(
              top: 0,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Semantics(
                    button: true,
                    label: l.navFourAskZad,
                    child: GestureDetector(
                      key: const ValueKey<String>('four-tab-centre'),
                      onTap: onOpenChat,
                      child: Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: ZadColors.hero,
                          boxShadow: <BoxShadow>[
                            BoxShadow(
                              color: ZadColors.green800.withValues(alpha: 0.3),
                              blurRadius: 14,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.auto_awesome_rounded,
                          color: Colors.white,
                          size: 30,
                        ),
                      ),
                    ),
                  ),
                  if (hasCamera) ...<Widget>[
                    const SizedBox(width: 8),
                    Semantics(
                      button: true,
                      label: l.navCamera,
                      child: GestureDetector(
                        key: const ValueKey<String>('four-tab-camera'),
                        onTap: onOpenCamera,
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white,
                            border: Border.all(
                              color: ZadColors.green700.withValues(alpha: 0.35),
                            ),
                            boxShadow: <BoxShadow>[
                              BoxShadow(
                                color: ZadColors.green800.withValues(
                                  alpha: 0.2,
                                ),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.camera_alt_rounded,
                            color: ZadColors.green700,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The avatar's sheet: the account's two worlds, profile and premium, plus
/// Settings.
Future<void> showZadAccountSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) {
        final l = sheet.l10n;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              ZadSpacing.gutter,
              0,
              ZadSpacing.gutter,
              ZadSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                ZadWorldGroup(
                  title: ZadWorld.profile.label(l),
                  children: <Widget>[
                    for (final w in fourTabAccountWorlds)
                      ZadWorldMenuRow(
                        key: ValueKey<String>('account-${w.name}'),
                        art: w.art,
                        color: w.color,
                        title: w.label(l),
                        onTap: () {
                          Navigator.of(sheet).pop();
                          unawaited(openWorld(context, w));
                        },
                      ),
                    ZadWorldMenuRow(
                      key: const ValueKey<String>('account-settings'),
                      art: ZadIconArt.wrench,
                      color: ZadWorld.profile.color,
                      title: l.settingsWorldTitle,
                      onTap: () {
                        Navigator.of(sheet).pop();
                        unawaited(ZadScreens.showSettingsScreen(context));
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
