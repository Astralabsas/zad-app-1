/// The sister-sections strip of the section page template (plan row M1.2):
/// under a world's title, the other sections of the same room, one tap away,
/// the current one marked. Drawn by `ZadWorldScaffold(sisters: true)` through
/// `ZadSlots.worldSisters`.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/components/zad_pressable.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/home/presentation/sections_grid.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/world_tone.dart';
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
    final tone = ZadWorldTone.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: ZadSpacing.sm),
      child: SizedBox(
        height: 88 * MediaQuery.textScalerOf(context).scale(1).clamp(1, 1.4),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.gutter),
          itemCount: room.length,
          separatorBuilder: (_, _) => const SizedBox(width: ZadSpacing.xs),
          itemBuilder: (context, i) {
            final s = room[i];
            final on = s.id == current.id;
            final art = sectionArtOf(s);
            final label = s.label(context.l10n);
            return ZadPressable(
              semanticLabel: label,
              onPressed: on
                  ? null
                  : () {
                      // The page leaves first, as on «كل الأقسام».
                      final host = Navigator.of(context).context;
                      Navigator.of(context).maybePop();
                      unawaited(s.open(host));
                    },
              child: Container(
                width: 84,
                padding: const EdgeInsets.symmetric(vertical: ZadSpacing.xs),
                decoration: BoxDecoration(
                  color: on ? tone.surface : null,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (art == null)
                      Icon(s.icon, size: 26, color: s.accent)
                    else
                      ZadArt.icon(art, size: 30),
                    const SizedBox(height: 2),
                    Text(
                      label,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: ZadType.labelMedium.copyWith(
                        fontSize: 13,
                        height: 1.2,
                        fontWeight: on ? FontWeight.w800 : FontWeight.w600,
                        color: on ? tone.ink : tone.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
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
