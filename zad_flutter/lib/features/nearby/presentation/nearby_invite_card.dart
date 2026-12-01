/// The picture card Home shows while a nearby bar has nothing yet: a drawing
/// in the shared halo ([ZadHeroArt], calm, still with reduced motion) beside
/// the line, the whole card one tap.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/components/zad_sheet_hero.dart';
import 'package:zad/core/design/foundation/squircle.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';

/// The card.
class NearbyInviteCard extends StatelessWidget {
  /// Creates the card.
  const new({
    required this.art,
    required this.line,
    required this.onTap,
    this.tint,
    super.key,
  });

  /// Its drawing.
  final ZadIconArt art;

  /// What it says.
  final String line;

  /// Where a tap leads.
  final VoidCallback onTap;

  /// The halo's colour; the app's green when null.
  final Color? tint;

  @override
  Widget build(BuildContext context) => Material(
    color: ZadColors.mint50,
    shape: zadSquircle(ZadRadii.cardLarge),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(ZadSpacing.md),
        child: Row(
          children: <Widget>[
            ZadHeroArt(art: ZadArt.icon(art, size: 48), size: 80, tint: tint),
            const SizedBox(width: ZadSpacing.md),
            Expanded(child: Text(line, style: ZadType.titleSmall)),
          ],
        ),
      ),
    ),
  );
}
