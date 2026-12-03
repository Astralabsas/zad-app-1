/// «واقف في حاجة؟»: one button under every cook-along step. It takes the
/// customer's question and sends it, with the step and the recipe, down the
/// existing chef path (the one chat, `ChatController.send`); Zado's reply
/// comes back as a speech bubble under the step.
///
/// The wait can be long, so it is never a bare spinner: a small scene of Zado
/// stirring with chef lines that rotate, the paced wait ad underneath
/// (`ZadAiWaitAd` through `ZadScene.adSlot`), and a cancel that always works.
/// A failure is a card with a retry, not a snack bar. Cancel drops the
/// question and its turn, so a late answer never shows up in the main chat.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/components/zad_scene.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/ads/presentation/ai_wait_ad.dart';
import 'package:zad/shared/chat/application/chat_controller.dart';
import 'package:zad/shared/quota/domain/ad_kind.dart';
import 'package:zad/shared/quota/presentation/ad_or_premium_actions.dart';

/// What the chef is asked, in the words the model reads. Data, not display
/// text: it is sent, never shown.
// l10n: data-begin
@visibleForTesting
String chefStepQuestion({
  required String recipe,
  required int step,
  required String stepText,
  required String question,
}) =>
    'أنا بطبخ «$recipe» وواقف في الخطوة $step: $stepText\n'
    'سؤالي: $question\n'
    'رد باختصار وبشكل عملي.';
// l10n: data-end

enum _Phase { idle, composing, waiting, answered, failed }

enum _Fail { generic, busy, locked }

/// The button, the question box, the wait scene, the answer bubble.
class ChefStepAsk extends ConsumerStatefulWidget {
  /// Creates it for step [step] (1-based) of [recipeName].
  const new({
    required this.recipeName,
    required this.step,
    required this.stepText,
    super.key,
  });

  /// The dish.
  final String recipeName;

  /// The step's number, from 1.
  final int step;

  /// The step as written.
  final String stepText;

  @override
  ConsumerState<ChefStepAsk> createState() => _ChefStepAskState();
}

class _ChefStepAskState extends ConsumerState<ChefStepAsk> {
  final TextEditingController _field = TextEditingController();
  _Phase _phase = _Phase.idle;
  _Fail _fail = _Fail.generic;
  String _answer = '';
  String _prompt = '';
  String? _failedMessageId;
  // The refused reply, when the balance is why, and whether an ad helps.
  ({String id, bool adCanHelp})? _locked;
  // The refused question is being sent again from the ad sheet.
  bool _sentElsewhere = false;
  // Bumped on cancel and on every ask, so a stale answer is ignored.
  int _token = 0;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  Future<void> _ask() async {
    final question = _field.text.trim();
    if (question.isEmpty) return;
    _prompt = chefStepQuestion(
      recipe: widget.recipeName,
      step: widget.step,
      stepText: widget.stepText,
      question: question,
    );
    await _run((chat) => chat.send(_prompt));
  }

  Future<void> _retry() async {
    final id = _failedMessageId;
    if (id != null &&
        ref.read(chatControllerProvider).messages.any((m) {
          return m.id == id;
        })) {
      await _run((chat) => chat.retry(id));
    } else {
      await _run((chat) => chat.send(_prompt));
    }
  }

  Future<void> _run(Future<void> Function(ChatController chat) go) async {
    if (ref.read(chatControllerProvider).isAwaitingReply) {
      setState(() {
        _phase = _Phase.failed;
        _fail = _Fail.busy;
      });
      return;
    }
    final token = ++_token;
    setState(() => _phase = _Phase.waiting);
    try {
      await go(ref.read(chatControllerProvider.notifier));
    } on Object {
      // Settled below from what the chat holds.
    }
    if (!mounted || token != _token) return;
    _settle();
  }

  void _settle() {
    final messages = ref.read(chatControllerProvider).messages;
    final last = messages.lastOrNull;
    if (last != null && !last.isUser) {
      if (last.lock != null) {
        setState(() {
          _phase = _Phase.failed;
          _fail = _Fail.locked;
          _locked = (id: last.id, adCanHelp: last.lock!.adCanHelp);
        });
        return;
      }
      if (last.text.trim().isNotEmpty) {
        setState(() {
          _phase = _Phase.answered;
          _answer = last.text.trim();
        });
        return;
      }
    }
    setState(() {
      _phase = _Phase.failed;
      _fail = _Fail.generic;
      _failedMessageId = last != null && last.isUser ? last.id : null;
    });
  }

  void _close() {
    // A question still waiting is dropped whole, so its late answer never
    // shows up in the main chat after this card is gone.
    if (_phase == _Phase.waiting) {
      unawaited(ref.read(chatControllerProvider.notifier).discardTurn());
    }
    _token++;
    setState(() => _phase = _Phase.idle);
  }

  @override
  Widget build(BuildContext context) {
    // The ad sheet sends the refused question again itself; a locked card
    // follows that turn and shows its answer.
    if (_sentElsewhere || (_phase == _Phase.failed && _fail == _Fail.locked)) {
      ref.listen(chatControllerProvider.select((v) => v.isAwaitingReply), (
        _,
        awaiting,
      ) {
        if (awaiting && _phase == _Phase.failed && _fail == _Fail.locked) {
          _sentElsewhere = true;
          setState(() => _phase = _Phase.waiting);
        } else if (!awaiting && _sentElsewhere) {
          _sentElsewhere = false;
          if (_phase == _Phase.waiting) _settle();
        }
      });
    }
    final l = context.l10n;
    final body = switch (_phase) {
      _Phase.idle => Align(
        alignment: AlignmentDirectional.centerStart,
        child: OutlinedButton.icon(
          key: const ValueKey<String>('chef-stuck'),
          onPressed: () => setState(() => _phase = _Phase.composing),
          icon: const Icon(Icons.help_outline_rounded, size: 20),
          label: Text(l.chefStuckButton),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 48),
            foregroundColor: ZadWorldColors.chef,
          ),
        ),
      ),
      _Phase.composing => _Composer(
        controller: _field,
        onSend: () => unawaited(_ask()),
        onCancel: _close,
      ),
      _Phase.waiting => _WaitScene(onCancel: _close),
      _Phase.answered => _Bubble(text: _answer, onClose: _close),
      _Phase.failed => _FailCard(
        fail: _fail,
        onRetry: () => unawaited(_retry()),
        onClose: _close,
        watchAd: _locked?.adCanHelp ?? false,
        onEarned: () {
          final id = _locked?.id;
          if (id != null) unawaited(_run((chat) => chat.resendAfterAd(id)));
        },
      ),
    };
    // A zero-length AnimatedSize re-dirties itself in layout, so reduced
    // motion gets the plain child.
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return body;
    return AnimatedSize(
      duration: const Duration(milliseconds: 240),
      alignment: Alignment.topCenter,
      child: body,
    );
  }
}

class _Composer extends StatelessWidget {
  const new({
    required this.controller,
    required this.onSend,
    required this.onCancel,
  });

  final TextEditingController controller;
  final VoidCallback onSend;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        TextField(
          key: const ValueKey<String>('chef-stuck-field'),
          controller: controller,
          autofocus: true,
          minLines: 1,
          maxLines: 3,
          textInputAction: TextInputAction.send,
          onSubmitted: (_) => onSend(),
          decoration: InputDecoration(hintText: l.chefStuckField),
        ),
        const SizedBox(height: ZadSpacing.sm),
        Row(
          children: <Widget>[
            TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(72, 48)),
              onPressed: onCancel,
              child: Text(l.chefStuckCancel),
            ),
            const Spacer(),
            FilledButton(
              key: const ValueKey<String>('chef-stuck-send'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(96, 48),
                backgroundColor: ZadWorldColors.chef,
              ),
              onPressed: onSend,
              child: Text(l.chefStuckSend),
            ),
          ],
        ),
      ],
    );
  }
}

// The waiting scene: Zado stirring, a chef line that changes every few
// seconds, the paced wait ad, and a cancel. Under reduced motion he holds one
// frame and the line stays put.
class _WaitScene extends ConsumerStatefulWidget {
  const new({required this.onCancel});

  final VoidCallback onCancel;

  @override
  ConsumerState<_WaitScene> createState() => _WaitSceneState();
}

class _WaitSceneState extends ConsumerState<_WaitScene>
    with SingleTickerProviderStateMixin {
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );
  Timer? _lines;
  int _line = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (still) {
      _loop
        ..stop()
        ..value = 0.2;
      _lines?.cancel();
      _lines = null;
    } else {
      if (!_loop.isAnimating) _loop.repeat();
      _lines ??= Timer.periodic(const Duration(milliseconds: 2600), (_) {
        if (mounted) setState(() => _line++);
      });
    }
  }

  @override
  void dispose() {
    _lines?.cancel();
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final lines = <String>[
      l.chefStuckWait1,
      l.chefStuckWait2,
      l.chefStuckWait3,
      l.chefStuckWait4,
    ];
    final text = lines[_line % lines.length];
    return ZadScene(
      adAllowed: ref.watch(adsAllowedProvider),
      adSlot: const ZadAiWaitAd(),
      child: DecoratedBox(
        key: const ValueKey<String>('chef-stuck-wait'),
        decoration: BoxDecoration(
          color: ZadWorldColors.chef.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(ZadRadii.cardLarge),
        ),
        child: Padding(
          padding: const EdgeInsets.all(ZadSpacing.md),
          child: Column(
            children: <Widget>[
              SizedBox(
                height: 120,
                width: double.infinity,
                child: RepaintBoundary(
                  child: CustomPaint(painter: _StirringZado(_loop)),
                ),
              ),
              const SizedBox(height: ZadSpacing.sm),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    text,
                    key: ValueKey<String>(text),
                    textAlign: TextAlign.center,
                    style: ZadType.bodyMedium.copyWith(color: ZadColors.slate),
                  ),
                ),
              ),
              const SizedBox(height: ZadSpacing.xs),
              TextButton(
                key: const ValueKey<String>('chef-stuck-cancel'),
                style: TextButton.styleFrom(minimumSize: const Size(88, 48)),
                onPressed: widget.onCancel,
                child: Text(l.chefStuckCancel),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const new({required this.text, required this.onClose});

  final String text;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Row(
      key: const ValueKey<String>('chef-stuck-answer'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          width: 40,
          height: 40,
          child: CustomPaint(painter: _ZadoHead()),
        ),
        const SizedBox(width: ZadSpacing.sm),
        Expanded(
          child: Semantics(
            container: true,
            label: l.chefStuckSaid,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: ZadColors.surface,
                border: Border.all(
                  color: ZadWorldColors.chef.withValues(alpha: 0.3),
                ),
                borderRadius: const BorderRadiusDirectional.only(
                  topStart: Radius.circular(4),
                  topEnd: Radius.circular(20),
                  bottomStart: Radius.circular(20),
                  bottomEnd: Radius.circular(20),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(ZadSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(text, style: ZadType.bodyMedium.copyWith(height: 1.6)),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(72, 48),
                          foregroundColor: ZadWorldColors.chef,
                        ),
                        onPressed: onClose,
                        child: Text(l.chefStuckClose),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _FailCard extends StatelessWidget {
  const new({
    required this.fail,
    required this.onRetry,
    required this.onClose,
    required this.watchAd,
    required this.onEarned,
  });

  final _Fail fail;
  final bool watchAd;
  final VoidCallback onEarned;
  final VoidCallback onRetry;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final line = switch (fail) {
      _Fail.generic => l.chefStuckFailed,
      _Fail.busy => l.chefStuckBusy,
      _Fail.locked => l.chefStuckLocked,
    };
    return DecoratedBox(
      key: const ValueKey<String>('chef-stuck-failed'),
      decoration: BoxDecoration(
        color: ZadColors.terracottaRust.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(ZadRadii.cardLarge),
      ),
      child: Padding(
        padding: const EdgeInsets.all(ZadSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(
                  ZadIcons.failed,
                  size: 22,
                  color: ZadColors.terracottaRust,
                ),
                const SizedBox(width: ZadSpacing.sm),
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      line,
                      style: ZadType.bodyMedium.copyWith(
                        color: ZadColors.terracottaRust,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (fail == _Fail.locked) ...<Widget>[
              const SizedBox(height: ZadSpacing.sm),
              AdOrPremiumActions(
                kind: AdKind.chat,
                watchAd: watchAd,
                onEarned: onEarned,
              ),
            ],
            const SizedBox(height: ZadSpacing.sm),
            Row(
              children: <Widget>[
                TextButton(
                  style: TextButton.styleFrom(minimumSize: const Size(72, 48)),
                  onPressed: onClose,
                  child: Text(l.chefStuckClose),
                ),
                const Spacer(),
                if (fail != _Fail.locked)
                  FilledButton.icon(
                    key: const ValueKey<String>('chef-stuck-retry'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(112, 48),
                      backgroundColor: ZadWorldColors.chef,
                    ),
                    onPressed: onRetry,
                    icon: const Icon(ZadIcons.retry, size: 18),
                    label: Text(l.chefStuckRetry),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// Zado's head under a toque, centred in whatever it gets (the bubble's
// avatar and the stirring scene share it).
void _paintHead(Canvas canvas, Offset c, double r) {
  final u = r / 11;
  canvas
    ..drawCircle(c, r, Paint()..color = ZadColors.green700)
    ..drawCircle(
      Offset(c.dx - 4 * u, c.dy + u),
      1.8 * u,
      Paint()..color = Colors.white,
    )
    ..drawCircle(
      Offset(c.dx + 4 * u, c.dy + u),
      1.8 * u,
      Paint()..color = Colors.white,
    )
    ..drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(c.dx, c.dy - 11 * u),
          width: 16 * u,
          height: 5 * u,
        ),
        Radius.circular(2 * u),
      ),
      Paint()..color = Colors.white,
    )
    ..drawCircle(
      Offset(c.dx - 5 * u, c.dy - 16 * u),
      5 * u,
      Paint()..color = Colors.white,
    )
    ..drawCircle(
      Offset(c.dx + u, c.dy - 18 * u),
      6 * u,
      Paint()..color = Colors.white,
    )
    ..drawCircle(
      Offset(c.dx + 7 * u, c.dy - 15 * u),
      4.5 * u,
      Paint()..color = Colors.white,
    );
}

class _ZadoHead extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) =>
      _paintHead(canvas, Offset(size.width / 2, size.height * 0.62), 11);

  @override
  bool shouldRepaint(_ZadoHead old) => false;
}

// Zado behind a pot, a spoon circling in it, steam rising: one loop, no state.
class _StirringZado extends CustomPainter {
  new(this.loop) : super(repaint: loop);

  final Animation<double> loop;

  @override
  void paint(Canvas canvas, Size size) {
    final t = loop.value;
    final a = t * 2 * math.pi;
    final cx = size.width / 2;
    final base = size.height - 6;
    _paintHead(canvas, Offset(cx, base - 62), 14);
    // Steam.
    for (var i = 0; i < 3; i++) {
      final p = (t + i / 3) % 1;
      final x = cx - 18 + i * 18;
      canvas.drawPath(
        Path()
          ..moveTo(x, base - 36 - p * 12)
          ..quadraticBezierTo(x - 5, base - 42 - p * 12, x, base - 48 - p * 12),
        Paint()
          ..color = const Color(0xFFB9BDB6).withValues(alpha: 1 - p)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      );
    }
    // The pot.
    canvas
      ..drawPath(
        Path()
          ..moveTo(cx - 40, base - 30)
          ..lineTo(cx + 40, base - 30)
          ..quadraticBezierTo(cx + 36, base, cx, base)
          ..quadraticBezierTo(cx - 36, base, cx - 40, base - 30)
          ..close(),
        Paint()..color = const Color(0xFFE5473C),
      )
      ..drawOval(
        Rect.fromCenter(center: Offset(cx, base - 30), width: 80, height: 12),
        Paint()..color = const Color(0xFFFFE1A8),
      );
    // The spoon, circling.
    final sx = cx + math.cos(a) * 16;
    final sy = base - 30 + math.sin(a) * 2.5;
    canvas.drawLine(
      Offset(sx, sy),
      Offset(sx + 20, sy - 36),
      Paint()
        ..color = const Color(0xFFC9955C)
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_StirringZado old) => false;
}
