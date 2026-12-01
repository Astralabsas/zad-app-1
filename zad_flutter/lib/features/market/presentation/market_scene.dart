/// The market scene (E7): Zado at the top of the market picker, saying in one
/// line what to do. Drawn inside [ZadScene].
///
/// Two states: [MarketPhase.picking] while no country is chosen,
/// [MarketPhase.picked] once the grid's `onSelect` gave one.
/// Ad point (E13): no interstitial (browsing at the first-run gate, nothing
/// is completed).
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/components/zad_scene.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';

/// Where the market scene is.
enum MarketPhase {
  /// No country picked yet.
  picking,

  /// A country is picked, «متابعة» is next.
  picked,
}

/// Zado and one line about the market picker.
class MarketScene extends StatelessWidget {
  /// Creates the scene.
  const new({required this.phase, super.key});

  /// The state to draw.
  final MarketPhase phase;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final line = switch (phase) {
      MarketPhase.picking => l.marketScenePicking,
      MarketPhase.picked => l.marketScenePicked,
    };
    final mood = switch (phase) {
      MarketPhase.picking => CompanionState.idle,
      MarketPhase.picked => CompanionState.happy,
    };
    return ZadScene(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: ZadSpacing.lg,
          vertical: ZadSpacing.sm,
        ),
        child: Row(
          key: ValueKey<String>('market-scene-${phase.name}'),
          children: <Widget>[
            CompanionOrb(
              state: mood,
              size: 64,
              animated: !MediaQuery.disableAnimationsOf(context),
            ),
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
