/// The nearby scene (E7): Zado at the top of «اللي جنبك», saying in one line
/// what he is doing or found. Drawn inside [ZadScene], so it enters like
/// every other scene.
///
/// Three states: [NearbyPhase.waiting] while locating or searching,
/// [NearbyPhase.empty] when nothing is near, location is off or no fix was
/// taken yet, [NearbyPhase.result] with how many shops were found. Ad point
/// (E13): none is drawn here. A finished search that found shops is a natural
/// break the list reports to `Interstitials`, which the pacer and kids mode
/// gate.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/components/zad_scene.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';

/// Where the scene is.
enum NearbyPhase {
  /// A fix or a search is in flight.
  waiting,

  /// Nothing near, location closed, or no search yet.
  empty,

  /// [NearbyScene.count] shops were found.
  result,
}

/// Zado and one line about what is near.
class NearbyScene extends StatelessWidget {
  /// Creates the scene.
  const new({required this.phase, this.count = 0, super.key});

  /// The state to draw.
  final NearbyPhase phase;

  /// Shops found inside the radius (for [NearbyPhase.result]).
  final int count;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final line = switch (phase) {
      NearbyPhase.waiting => l.nearbySceneWaiting,
      NearbyPhase.empty => l.nearbySceneEmpty,
      NearbyPhase.result => l.nearbySceneResult(count),
    };
    final mood = switch (phase) {
      NearbyPhase.waiting => CompanionState.focused,
      NearbyPhase.empty => CompanionState.idle,
      NearbyPhase.result => CompanionState.happy,
    };
    return ZadScene(
      child: Padding(
        padding: const EdgeInsets.only(bottom: ZadSpacing.sm),
        child: Row(
          key: ValueKey<String>('nearby-scene-${phase.name}'),
          children: <Widget>[
            CompanionOrb(state: mood, size: 64),
            const SizedBox(width: ZadSpacing.md),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  line,
                  style: ZadType.bodyMedium.copyWith(color: ZadColors.slate),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
