/// «المزيد»: the one calm list that ends a tab page. Everything the page used
/// to show as chips, badges or a grid stays one tap away in it.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:zad/core/design/components/zad_card.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// One line of the list.
class ZadMoreRow {
  /// A line with its own [label] and [open].
  const new({required this.label, required this.icon, required this.open});

  /// A world's own line: its name and art, opening its screen. Null while the
  /// world has no screen.
  static ZadMoreRow? world(ZadWorld world, ZadL10n l) {
    final screen = ZadScreens.worldScreen(world);
    if (screen == null) return null;
    return ZadMoreRow(
      label: world.label(l),
      icon: ZadArt.icon(world.art, size: 24),
      open: screen,
    );
  }

  /// What it says.
  final String label;

  /// The leading picture.
  final Widget icon;

  /// What a tap does.
  final OpenScreen open;
}

/// The list: a quiet title, then one card of lines.
class ZadMoreList extends StatelessWidget {
  /// Creates the list; nothing is drawn for no [rows].
  const new({required this.rows, super.key});

  /// The lines, in order.
  final List<ZadMoreRow> rows;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return const SizedBox.shrink();
    return Column(
      key: const ValueKey<String>('more-list'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(bottom: ZadSpacing.sm),
          child: Text(
            context.l10n.navMore,
            style: ZadType.labelLarge.copyWith(color: ZadColors.inkMuted),
          ),
        ),
        ZadCard(
          padding: EdgeInsets.zero,
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              children: <Widget>[
                for (var i = 0; i < rows.length; i++) ...<Widget>[
                  if (i > 0) const Divider(height: 1),
                  ListTile(
                    minTileHeight: 48,
                    leading: rows[i].icon,
                    title: Text(rows[i].label, style: ZadType.bodyLarge),
                    trailing: Icon(
                      ZadIcons.forward,
                      size: 16,
                      color: ZadColors.inkMuted,
                    ),
                    onTap: () => unawaited(rows[i].open(context)),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
