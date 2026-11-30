/// The launch moment, shown once per phone before the introduction: the
/// carrot hops in, Zado appears and sways a hello, «زاد» fades in under a soft
/// shine, then the slogan and the privacy promise. About three seconds; a tap
/// anywhere skips. With reduced motion the finished composition shows still
/// for a second and the moment ends.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_extended_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/companion/domain/companion_catalog.dart';
import 'package:zad/shared/orb/application/orb_accessory_controller.dart';
import 'package:zad/shared/orb/domain/orb_accessory.dart';
import 'package:zad/shared/orb/domain/orb_occasion.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';

/// How long the whole sequence runs.
const Duration kSplashDuration = Duration(milliseconds: 3000);

/// How long the still composition stays up under reduced motion.
const Duration kSplashStillHold = Duration(seconds: 1);

/// Zado before any account or store is read: always the bare classic one.
class _BareAccessory extends OrbAccessoryController {
  @override
  OrbAccessory build() => OrbAccessory.none;
}

/// The launch moment. Calls [onDone] exactly once, when the sequence ends or
/// the customer taps.
class SplashMoment extends StatefulWidget {
  /// Creates it.
  const new({required this.onDone, super.key});

  /// Called once, when the moment is over.
  final VoidCallback onDone;

  @override
  State<SplashMoment> createState() => _SplashMomentState();
}

class _SplashMomentState extends State<SplashMoment>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: kSplashDuration,
  );
  Timer? _hold;
  bool _started = false;
  bool _done = false;

  late final Animation<double> _carrot = _span(0, 0.25, Curves.bounceOut);
  late final Animation<double> _zado = _span(0.20, 0.45, Curves.easeOutBack);
  late final Animation<double> _word = _span(0.45, 0.65, Curves.easeOut);
  late final Animation<double> _shine = _span(0.55, 0.85, Curves.easeInOut);
  late final Animation<double> _slogan = _span(0.65, 0.80, Curves.easeOut);
  late final Animation<double> _privacy = _span(0.80, 0.95, Curves.easeOut);

  Animation<double> _span(double a, double b, Curve curve) => CurvedAnimation(
    parent: _c,
    curve: Interval(a, b, curve: curve),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 1;
      _hold = Timer(kSplashStillHold, _finish);
      return;
    }
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) _finish();
    });
    _c.forward();
  }

  void _finish() {
    if (_done) return;
    _done = true;
    _hold?.cancel();
    widget.onDone();
  }

  @override
  void dispose() {
    _hold?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final primary = context.zadExt.primaryDark;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _finish,
      child: Scaffold(
        body: DecoratedBox(
          decoration: BoxDecoration(gradient: ZadColors.canvas),
          child: Center(
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, _) => Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  _carrotLogo(l.introLogoLabel),
                  const SizedBox(height: ZadSpacing.md),
                  _zadoPet(),
                  const SizedBox(height: ZadSpacing.md),
                  _wordmark(l.appTitle, primary),
                  const SizedBox(height: ZadSpacing.lg),
                  _line(
                    const ValueKey('splash_slogan'),
                    _slogan,
                    l.splashSlogan,
                    ZadType.titleMedium.copyWith(color: primary),
                  ),
                  const SizedBox(height: ZadSpacing.sm),
                  _line(
                    const ValueKey('splash_privacy'),
                    _privacy,
                    l.splashPrivacy,
                    ZadType.bodyMedium.copyWith(color: ZadColors.inkMuted),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _carrotLogo(String label) => Opacity(
    key: const ValueKey('splash_carrot'),
    opacity: math.min(1, _carrot.value * 4),
    child: Transform.translate(
      offset: Offset(0, -80 * (1 - _carrot.value)),
      child: SvgPicture.asset(
        'assets/brand/carrot_logo.svg',
        width: 72,
        height: 72,
        semanticsLabel: label,
      ),
    ),
  );

  Widget _zadoPet() {
    // Appears, then sways side to side as a wave while the word comes in.
    final sway =
        math.sin(_c.value * math.pi * 10) *
        0.12 *
        (_c.value > 0.3 && _c.value < 0.6 ? 1 : 0);
    return Opacity(
      key: const ValueKey('splash_zado'),
      opacity: _zado.value.clamp(0.0, 1.0),
      child: Transform.rotate(
        angle: sway,
        child: Transform.scale(
          scale: 0.6 + 0.4 * _zado.value,
          child: ProviderScope(
            overrides: [orbAccessoryProvider.overrideWith(_BareAccessory.new)],
            child: ExcludeSemantics(
              child: CompanionOrb(
                size: 120,
                animated: !MediaQuery.disableAnimationsOf(context),
                look: const CompanionLook(),
                occasion: OrbOccasion.none,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _wordmark(String text, Color color) {
    final t = _shine.value;
    return Opacity(
      key: const ValueKey('splash_word'),
      opacity: _word.value.clamp(0.0, 1.0),
      child: ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (rect) => LinearGradient(
          colors: <Color>[color, ZadColors.mintGlow, color],
          stops: <double>[
            (t - 0.25).clamp(0.0, 1.0),
            t.clamp(0.0, 1.0),
            (t + 0.25).clamp(0.0, 1.0),
          ],
        ).createShader(rect),
        child: Text(text, style: ZadType.displayLarge.copyWith(color: color)),
      ),
    );
  }

  Widget _line(Key key, Animation<double> a, String text, TextStyle style) =>
      Opacity(
        key: key,
        opacity: a.value.clamp(0.0, 1.0),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.xl),
          child: Text(text, textAlign: TextAlign.center, style: style),
        ),
      );
}
