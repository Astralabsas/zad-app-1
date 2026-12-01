/// A game's name in its top bar, with its drawing beside it (E25): it takes no
/// height from the field.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';

/// The title.
class GameTitle extends StatelessWidget {
  /// Creates it.
  const new({required this.art, required this.title, super.key});

  /// The game's drawing.
  final ZadIconArt art;

  /// The game's name.
  final String title;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      ZadArt.icon(art, size: 28),
      const SizedBox(width: ZadSpacing.sm),
      Flexible(child: Text(title, overflow: TextOverflow.ellipsis)),
    ],
  );
}
