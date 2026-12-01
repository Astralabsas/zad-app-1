/// An [AlertDialog] with a picture at its head (E25) that folds away with the
/// keyboard up or on a short screen, without losing what is typed in it.
///
/// `AlertDialog.icon` must not flip between a widget and null while the dialog
/// is open: in a scrollable dialog the icon, title and content are unkeyed
/// neighbours, so removing the icon rebuilds the content and a `TextField` in
/// it drops its focus (and the keyboard with it). Use this instead of building
/// the icon by hand.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/components/zad_sheet_hero.dart';

/// A dialog with a pictured head.
class ZadHeroDialog extends StatelessWidget {
  /// Creates it. The fields are [AlertDialog]'s, except for the picture.
  const new({
    required this.art,
    required this.title,
    this.tint,
    this.content,
    this.actions,
    this.scrollable = false,
    super.key,
  });

  /// The drawing; the caller builds it (core/ may not import shared/).
  final Widget art;

  /// The halo's colour; the app's green when null.
  final Color? tint;

  /// The dialog's title.
  final Widget title;

  /// The dialog's body.
  final Widget? content;

  /// The dialog's buttons.
  final List<Widget>? actions;

  /// Whether the title and body scroll together.
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    // Asked above the AlertDialog, which hides the keyboard's inset from
    // its content.
    final compact = ZadSheetHero.compactIn(context);
    return AlertDialog(
      // Never null: the slot keeps the children in place. Folded, it is only
      // the room a title without an icon keeps above itself.
      icon: compact
          ? const SizedBox.shrink()
          : ZadHeroArt(art: art, size: 72, tint: tint),
      iconPadding: compact ? const EdgeInsets.only(top: 24) : null,
      title: title,
      content: content,
      actions: actions,
      scrollable: scrollable,
    );
  }
}
