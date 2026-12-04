/// The support scene (E7): Zado at the top of the help chat, saying in one
/// line where the conversation is. Drawn inside [ZadScene].
///
/// Three states: [SupportPhase.waiting] before any message,
/// [SupportPhase.chatting] once the chat has started, [SupportPhase.ticketSent]
/// after a ticket reached the support team.
/// Ad point (E13): none, on purpose (support); the chat keeps its own inline
/// ad under the assistant's answer.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/components/zad_scene.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';

/// Where the support scene is.
enum SupportPhase {
  /// No message yet.
  waiting,

  /// The chat is going.
  chatting,

  /// A ticket was sent to the support team.
  ticketSent,
}

/// Zado and one line about the support chat.
class SupportScene extends StatelessWidget {
  /// Creates the scene.
  const new({required this.phase, super.key});

  /// The state to draw.
  final SupportPhase phase;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final line = switch (phase) {
      SupportPhase.waiting => l.supportSceneWaiting,
      SupportPhase.chatting => l.supportSceneChatting,
      SupportPhase.ticketSent => l.supportSceneTicketSent,
    };
    final mood = switch (phase) {
      SupportPhase.waiting => CompanionState.idle,
      SupportPhase.chatting => CompanionState.focused,
      SupportPhase.ticketSent => CompanionState.happy,
    };
    return ZadScene(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: ZadSpacing.lg,
          vertical: ZadSpacing.sm,
        ),
        child: Row(
          key: ValueKey<String>('support-scene-${phase.name}'),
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
