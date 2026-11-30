/// The AI scene (E7): Zado on the brain screen, saying in one line what the
/// AI is doing. Drawn inside [ZadScene], so it enters like every other scene.
///
/// Three states: [AiPhase.waiting] while the report is written,
/// [AiPhase.empty] when there are too few expenses to analyse,
/// [AiPhase.result] when the report is in. Ad point (E13): none is drawn
/// here. A report that landed is a natural break the screen reports to
/// `Interstitials`, which the pacer and kids mode gate.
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
enum AiPhase {
  /// The AI is writing the report.
  waiting,

  /// Fewer expenses than the AI needs; [AiScene.count] are logged.
  empty,

  /// The report is in.
  result,
}

/// Zado and one line about the AI.
class AiScene extends StatelessWidget {
  /// Creates the scene.
  const new({required this.phase, this.count = 0, super.key});

  /// The state to draw.
  final AiPhase phase;

  /// Expenses logged so far (the empty state).
  final int count;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final line = switch (phase) {
      AiPhase.waiting => l.aiSceneWaiting,
      AiPhase.empty => l.aiSceneEmpty(count),
      AiPhase.result => l.aiSceneResult,
    };
    final mood = switch (phase) {
      AiPhase.waiting => CompanionState.focused,
      AiPhase.empty => CompanionState.idle,
      AiPhase.result => CompanionState.happy,
    };
    return ZadScene(
      child: Padding(
        padding: const EdgeInsets.only(bottom: ZadSpacing.sm),
        child: Row(
          key: ValueKey<String>('ai-scene-${phase.name}'),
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
