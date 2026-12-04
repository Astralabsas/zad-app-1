/// The budget suggestion scene (E7): Zado above the budget suggestion card,
/// saying in one line where the suggestion is. Drawn inside [ZadScene].
///
/// Three states: [BudgetSuggestionPhase.idle] while a figure is offered,
/// [BudgetSuggestionPhase.applied] after the apply button,
/// [BudgetSuggestionPhase.dismissed] after the dismiss button.
/// Ad point (E13): no interstitial (browsing, no completion moment).
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/components/zad_scene.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';

/// Where the suggestion is.
enum BudgetSuggestionPhase {
  /// A figure is offered.
  idle,

  /// The customer applied it.
  applied,

  /// The customer dismissed it.
  dismissed,
}

/// Zado and one line about the suggestion.
class BudgetSuggestionScene extends StatelessWidget {
  /// Creates the scene.
  const new({required this.phase, super.key});

  /// The state to draw.
  final BudgetSuggestionPhase phase;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final line = switch (phase) {
      BudgetSuggestionPhase.idle => l.budgetSuggestionSceneIdle,
      BudgetSuggestionPhase.applied => l.budgetSuggestionSceneApplied,
      BudgetSuggestionPhase.dismissed => l.budgetSuggestionSceneDismissed,
    };
    final mood = switch (phase) {
      BudgetSuggestionPhase.idle => CompanionState.focused,
      BudgetSuggestionPhase.applied => CompanionState.happy,
      BudgetSuggestionPhase.dismissed => CompanionState.idle,
    };
    return ZadScene(
      child: Padding(
        padding: const EdgeInsets.only(bottom: ZadSpacing.sm),
        child: Row(
          key: ValueKey<String>('budget-suggestion-scene-${phase.name}'),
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
