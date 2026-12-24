/// A page's own buttons in one docked row: photograph, talk, add.
///
/// The same three, in the same order, on every page: at the thumb, always in
/// sight and covering nothing (owner, 2026-12-23: «اهم الاذرار بعيدة»). They
/// used to sit beside the title and left with the first scroll. A page only
/// says what its camera reads and what its «إضافة» adds.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/navigation/zad_screens.dart';

/// One button: the word on it, what it does, and the longer name a screen
/// reader says when the word alone does not tell.
typedef ZadPageAction = ({String label, String? hint, VoidCallback onTap});

/// [child] with [actions] docked under it, both clear of what floats at the
/// bottom (the shell's bar): for a page with a scroll of its own. A
/// `ZadWorldScaffold` page passes the row as its `bottomBar` instead.
class ZadDocked extends StatelessWidget {
  /// Creates the frame.
  const new({required this.actions, required this.child, super.key});

  /// The row.
  final ZadPageActions actions;

  /// The page over it.
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
    child: Column(
      children: <Widget>[
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeBottom: true,
            child: child,
          ),
        ),
        actions,
      ],
    ),
  );
}

/// The row.
class ZadPageActions extends StatelessWidget {
  /// Creates the row; [photo] null opens the camera's list of choices, [add]
  /// null leaves the button out, [onTalk] null opens the voice sheet.
  const new({this.photo, this.add, this.onTalk, this.photoKey, super.key});

  /// What this page photographs.
  final ZadPageAction? photo;

  /// What this page adds.
  final ZadPageAction? add;

  /// Talk to زاد.
  final VoidCallback? onTalk;

  /// The guided tour's anchor on the camera.
  final Key? photoKey;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final camera =
        photo ??
        (
          label: l.actionPhoto,
          hint: l.navCamera,
          onTap: () => unawaited(ZadScreens.openZadCamera(context)),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ZadSpacing.gutter,
        ZadSpacing.sm,
        ZadSpacing.gutter,
        ZadSpacing.sm,
      ),
      child: Row(
        spacing: ZadSpacing.sm,
        children: <Widget>[
          Expanded(
            child: KeyedSubtree(
              key: photoKey,
              child: _Button(
                key: const ValueKey<String>('page-camera'),
                action: camera,
                icon: Icons.photo_camera_rounded,
                strong: true,
              ),
            ),
          ),
          Expanded(
            child: _Button(
              key: const ValueKey<String>('page-voice'),
              action: (
                label: l.actionTalk,
                hint: l.navVoiceAssistant,
                onTap:
                    onTalk ??
                    () => unawaited(ZadScreens.showVoiceSheet(context)),
              ),
              icon: Icons.mic_rounded,
            ),
          ),
          if (add case final a?)
            Expanded(
              child: _Button(
                key: const ValueKey<String>('page-add'),
                action: a,
                icon: Icons.add_rounded,
              ),
            ),
        ],
      ),
    );
  }
}

class _Button extends StatelessWidget {
  const new({
    required this.action,
    required this.icon,
    this.strong = false,
    super.key,
  });

  final ZadPageAction action;
  final IconData icon;

  /// The filled one: the camera, the button customers could not find.
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ink = strong ? scheme.onPrimary : scheme.primary;
    final name = action.hint ?? action.label;
    return Tooltip(
      message: name,
      excludeFromSemantics: true,
      child: Semantics(
        container: true,
        button: true,
        label: name,
        onTap: action.onTap,
        excludeSemantics: true,
        child: Material(
          color: strong ? scheme.primary : scheme.surface,
          elevation: 2,
          shadowColor: const Color(0x55000000),
          borderRadius: BorderRadius.circular(ZadRadii.card),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: action.onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: ZadSpacing.xs,
                  vertical: 4,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Icon(icon, size: 22, color: ink),
                    // One line at any text size and in any language: it
                    // shrinks before it wraps or is cut.
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        action.label,
                        maxLines: 1,
                        style: TextStyle(
                          color: ink,
                          fontSize: 13,
                          height: 1.25,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
