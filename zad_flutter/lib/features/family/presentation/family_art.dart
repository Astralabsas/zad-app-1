/// The family screens' pictures (E25): the head of a dialog, the little row
/// that stands where a list is still on its way, and the line with a drawing
/// that replaces a bare "nothing here".
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/components/zad_sheet_hero.dart';
import 'package:zad/core/design/components/zad_shop_motion.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';

/// A dialog's picture, for `AlertDialog.icon`. Null with the keyboard up or
/// on a short screen: the fields and buttons get the room.
///
/// [context] must be the one above the dialog, which still sees the
/// keyboard's inset.
Widget? familyDialogHero(
  BuildContext context,
  ZadIconArt art, {
  Color tint = ZadWorldColors.family,
}) => ZadSheetHero.compactIn(context)
    ? null
    : ZadHeroArt(art: ZadArt.icon(art, size: 64), size: 72, tint: tint);

/// The family's data is still being read.
class FamilyLoading extends StatelessWidget {
  /// Creates it.
  const new({required this.art, super.key});

  /// The drawing of what is on its way.
  final ZadIconArt art;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: ZadSpacing.xl),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ZadHeroArt(
          art: ZadArt.icon(art, size: 64),
          tint: ZadWorldColors.family,
        ),
        const SizedBox(height: ZadSpacing.md),
        const ClipRRect(
          borderRadius: BorderRadius.all(Radius.circular(4)),
          child: SizedBox(width: 120, height: 8, child: ZadShimmer()),
        ),
        const SizedBox(height: ZadSpacing.sm),
        Text(
          context.l10n.familyLoading,
          textAlign: TextAlign.center,
          style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
        ),
      ],
    ),
  );
}

/// A small drawing beside one quiet line.
class FamilyArtLine extends StatelessWidget {
  /// Creates the line.
  const new({
    required this.art,
    required this.text,
    this.style,
    this.loading = false,
    super.key,
  });

  /// The drawing.
  final ZadIconArt art;

  /// The line.
  final String text;

  /// The line's style; a muted small one when null.
  final TextStyle? style;

  /// A light sweeps under the drawing while the line's data is on its way.
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final picture = ZadArt.icon(art, size: 32);
    return Row(
      children: <Widget>[
        if (loading)
          ClipOval(
            child: SizedBox.square(
              dimension: 40,
              child: ZadShimmer(child: picture),
            ),
          )
        else
          picture,
        const SizedBox(width: ZadSpacing.sm),
        Expanded(
          child: Text(
            text,
            style:
                style ?? ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
          ),
        ),
      ],
    );
  }
}
