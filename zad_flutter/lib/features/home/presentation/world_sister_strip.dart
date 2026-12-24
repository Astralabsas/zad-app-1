/// The sister-sections strip of the section page template (plan row M1.2):
/// under a world's title, the other sections of the same room, one tap away,
/// the current one marked. Drawn by `ZadWorldScaffold(sisters: true)` through
/// `ZadSlots.worldSisters`.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/home/presentation/sections_grid.dart';
import 'package:zad/shared/worlds/world_tabs.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// The strip for [world]; nothing when its section has no visible sister.
class WorldSisterStrip extends ConsumerWidget {
  /// Creates the strip.
  const new({required this.world, super.key});

  /// The world page it sits on.
  final ZadWorld world;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = sectionOfWorld(world);
    if (current == null) return const SizedBox.shrink();
    final room = <ZadSection>[
      for (final s in zadSections)
        if (s.group == current.group && _visible(s, ref)) s,
    ];
    if (room.length < 2) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(
        top: ZadSpacing.sm,
        left: ZadSpacing.gutter,
        right: ZadSpacing.gutter,
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          // The house page's buttons; they share the width until a name would
          // be too small, then the strip scrolls with the next one peeking.
          final share = box.maxWidth / room.length;
          final width = share < 76 ? 76.0 : share;
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  for (final s in room)
                    SizedBox(
                      width: width,
                      child: ZadWorldTab(
                        art: sectionArtOf(s),
                        icon: s.icon,
                        color: sectionColorOf(s),
                        label: s.label(context.l10n),
                        selected: s.id == current.id,
                        onTap: s.id == current.id
                            ? null
                            : () {
                                // The page leaves first, as on «كل الأقسام».
                                final host = Navigator.of(context).context;
                                Navigator.of(context).maybePop();
                                unawaited(s.open(host));
                              },
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// A section's own gate; a gate that cannot answer (its data is not there
/// yet) hides the sister rather than showing an adult-only one.
bool _visible(ZadSection s, WidgetRef ref) {
  try {
    return s.visibleWhen?.call(ref) ?? true;
  } on Object {
    return false;
  }
}
