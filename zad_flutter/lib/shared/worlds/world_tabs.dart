/// A row of picture buttons, all on screen at once: a picture in its place's
/// colour with its name under it.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';
import 'package:zad/shared/worlds/world_row.dart';
import 'package:zad/shared/worlds/world_tone.dart';

/// The row: equal shares of the width and never a sideways scroll, because a
/// button past the edge is a button nobody finds (owner, 2026-12-24).
class ZadWorldTabs extends StatelessWidget {
  /// Creates the row.
  const new({required this.tabs, super.key});

  /// The buttons, in order.
  final List<ZadWorldTab> tabs;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[for (final t in tabs) Expanded(child: t)],
    ),
  );
}

/// One button of the row.
class ZadWorldTab extends StatelessWidget {
  /// Creates the button.
  const new({
    required this.art,
    required this.color,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.icon,
    super.key,
  });

  /// The picture.
  final ZadIconArt? art;

  /// Drawn when there is no picture.
  final IconData? icon;

  /// The place's colour.
  final Color color;

  /// The name under the picture.
  final String label;

  /// Whether its page is the one showing.
  final bool selected;

  /// Opens it; null on a page that is already there.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(ZadRadii.chip),
      side: selected ? BorderSide(color: color, width: 1.5) : BorderSide.none,
    );
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? color.withValues(alpha: 0.12) : Colors.transparent,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                ZadWorldTile(
                  color: color,
                  size: 40,
                  child: art == null
                      ? Icon(icon, size: 24, color: color)
                      : ZadArt.icon(art!, size: 28),
                ),
                const SizedBox(height: 2),
                // A long name gets smaller, never cut.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    style: ZadType.labelSmall.copyWith(
                      // The place's colour is too pale for small text.
                      color: ZadWorldTone.of(context).ink,
                      fontWeight: FontWeight.w800,
                    ),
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
