/// The support world's scene (E7): painted chat bubbles beside Zado, and the
/// one line that says where the conversation is.
///
/// Three states: [SupportPhase.waiting] before any message,
/// [SupportPhase.chatting] once the chat has started, [SupportPhase.ticketSent]
/// after a ticket reached the support team.
/// Ad point (E13): none, on purpose (support); the chat keeps its own inline
/// ad under the assistant's answer.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/worlds/world_scene.dart';

/// Where the support scene is.
enum SupportPhase {
  /// No message yet.
  waiting,

  /// The chat is going.
  chatting,

  /// A ticket was sent to the support team.
  ticketSent;

  /// The state line under the title.
  String line(ZadL10n l) => switch (this) {
    SupportPhase.waiting => l.supportSceneWaiting,
    SupportPhase.chatting => l.supportSceneChatting,
    SupportPhase.ticketSent => l.supportSceneTicketSent,
  };

  /// Zado's pose.
  CompanionState get pose => switch (this) {
    SupportPhase.waiting => CompanionState.idle,
    SupportPhase.chatting => CompanionState.focused,
    SupportPhase.ticketSent => CompanionState.happy,
  };
}

/// Paints chat bubbles that bob a little; a third once chatting, and a glow
/// once a ticket was sent.
class SupportWorldScene extends CustomPainter {
  /// Creates the painter.
  new(this.loop, {required this.phase}) : super(repaint: loop);

  /// The scaffold's loop.
  final Animation<double> loop;

  /// The state to draw.
  final SupportPhase phase;

  @override
  void paint(Canvas canvas, Size size) {
    final t = loop.value;
    paintWorldGround(canvas, ZadWorldColors.chat);
    _bubble(
      canvas,
      const Rect.fromLTWH(210, 40, 150, 54),
      Colors.white,
      worldBob(t, amplitude: 3),
    );
    _bubble(
      canvas,
      const Rect.fromLTWH(250, 108, 150, 54),
      ZadWorldColors.chat,
      worldBob(t, amplitude: 3, phase: 0.5),
    );
    if (phase != SupportPhase.waiting) {
      _bubble(
        canvas,
        const Rect.fromLTWH(210, 172, 110, 34),
        Colors.white,
        worldBob(t, amplitude: 2, phase: 0.25),
      );
    }
    if (phase == SupportPhase.ticketSent) {
      canvas.drawCircle(
        const Offset(396, 46),
        14 + worldTwinkle(t) * 3,
        Paint()..color = ZadWorldColors.chat.withValues(alpha: 0.35),
      );
    }
  }

  void _bubble(Canvas canvas, Rect r, Color color, double dy) {
    final box = RRect.fromRectAndRadius(
      r.shift(Offset(0, dy)),
      const Radius.circular(16),
    );
    canvas
      ..drawRRect(
        box.shift(const Offset(0, 4)),
        Paint()..color = ZadWorldColors.chat.withValues(alpha: 0.15),
      )
      ..drawRRect(box, Paint()..color = color);
    final line = Paint()
      ..color = (color == Colors.white ? ZadWorldColors.chat : Colors.white)
          .withValues(alpha: 0.45)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    final y = box.top + box.height / 2;
    canvas
      ..drawLine(
        Offset(box.left + 16, y - 6),
        Offset(box.right - 16, y - 6),
        line,
      )
      ..drawLine(
        Offset(box.left + 16, y + 6),
        Offset(box.right - 44, y + 6),
        line,
      );
  }

  @override
  bool shouldRepaint(SupportWorldScene old) => old.phase != phase;
}
