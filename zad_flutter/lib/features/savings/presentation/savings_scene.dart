/// The savings scene (E7): Zado at the top of «صناديق التجميع», saying in one
/// line where the funds stand. Drawn inside [ZadScene], so it enters like
/// every other scene.
///
/// Three states: [SavingsPhase.waiting] while the funds load,
/// [SavingsPhase.empty] when the family has none, [SavingsPhase.result] with
/// how many are complete. Ad point (E13): none is drawn here. A contribution
/// that saved is a natural break the card reports to `Interstitials`, which
/// the pacer and kids mode gate.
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
enum SavingsPhase {
  /// The funds are loading.
  waiting,

  /// The family has no fund yet.
  empty,

  /// There are funds; [SavingsScene.done] of [SavingsScene.total] complete.
  result,
}

/// Zado and one line about the funds.
class SavingsScene extends StatelessWidget {
  /// Creates the scene.
  const new({required this.phase, this.done = 0, this.total = 0, super.key});

  /// The state to draw.
  final SavingsPhase phase;

  /// Funds that reached their target.
  final int done;

  /// All active funds.
  final int total;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final allDone = phase == SavingsPhase.result && total > 0 && done >= total;
    final line = switch (phase) {
      SavingsPhase.waiting => l.savingsSceneWaiting,
      SavingsPhase.empty => l.savingsSceneEmpty,
      SavingsPhase.result =>
        allDone ? l.savingsSceneAllDone : l.savingsSceneProgress(done, total),
    };
    final mood = switch (phase) {
      SavingsPhase.waiting => CompanionState.focused,
      SavingsPhase.empty => CompanionState.idle,
      SavingsPhase.result =>
        allDone ? CompanionState.celebrating : CompanionState.happy,
    };
    return ZadScene(
      child: Padding(
        padding: const EdgeInsets.only(bottom: ZadSpacing.sm),
        child: Row(
          key: ValueKey<String>('savings-scene-${phase.name}'),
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
