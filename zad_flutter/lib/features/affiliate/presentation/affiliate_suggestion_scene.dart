/// The affiliate suggestion scene (E7): Zado above the shopping list's product
/// suggestions, saying in one line where they stand. Drawn inside [ZadScene].
///
/// Two states: [AffiliateSuggestionPhase.consent] until the customer agrees,
/// [AffiliateSuggestionPhase.browsing] while a product is shown.
/// Ad point (E13): no interstitial (browsing); the product card is the
/// commercial surface.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/components/zad_scene.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';

/// Where the suggestions are.
enum AffiliateSuggestionPhase {
  /// Waiting for the customer's consent.
  consent,

  /// A product suggestion is shown.
  browsing,
}

/// Zado and one line about the suggestion.
class AffiliateSuggestionScene extends StatelessWidget {
  /// Creates the scene.
  const new({required this.phase, super.key});

  /// The state to draw.
  final AffiliateSuggestionPhase phase;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final line = switch (phase) {
      AffiliateSuggestionPhase.consent => l.affiliateSuggestionSceneConsent,
      AffiliateSuggestionPhase.browsing => l.affiliateSuggestionSceneBrowsing,
    };
    final mood = switch (phase) {
      AffiliateSuggestionPhase.consent => CompanionState.idle,
      AffiliateSuggestionPhase.browsing => CompanionState.happy,
    };
    return ZadScene(
      child: Padding(
        padding: const EdgeInsets.only(bottom: ZadSpacing.sm),
        child: Row(
          key: ValueKey<String>('affiliate-suggestion-scene-${phase.name}'),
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
