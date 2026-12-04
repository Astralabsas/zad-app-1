/// Something is still being read (E25): the drawing of what is on its way in a
/// halo, with a light sweeping a short bar under it. Takes the place of a bare
/// spinner; still with reduced motion.
library;

import 'package:flutter/widgets.dart';
import 'package:zad/core/design/components/zad_sheet_hero.dart';
import 'package:zad/core/design/components/zad_shop_motion.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';

/// An illustrated loading state.
class ZadArtLoading extends StatelessWidget {
  /// Creates it.
  const new({required this.art, this.tint, super.key});

  /// The drawing; the caller builds it (core/ may not import shared/).
  final Widget art;

  /// The halo's colour; the app's green when null.
  final Color? tint;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: ZadSpacing.xl),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ZadHeroArt(art: art, tint: tint),
        const SizedBox(height: ZadSpacing.md),
        const ClipRRect(
          borderRadius: BorderRadius.all(Radius.circular(4)),
          child: SizedBox(width: 120, height: 8, child: ZadShimmer()),
        ),
      ],
    ),
  );
}
