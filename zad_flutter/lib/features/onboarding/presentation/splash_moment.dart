/// The launch moment, shown once per phone before the introduction: Zado is
/// there from the first frame, where the native splash left him, and waves his
/// raised hand; «زاد» fades in under a soft shine, then the slogan and the
/// privacy promise. About three seconds; a tap anywhere skips. With reduced
/// motion the finished composition shows still for a second and the moment
/// ends.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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

/// Zado's box, shared with the native splash's pictures
/// (tool/splash/render_splash_test.dart) so the hand-over does not jump.
const double kSplashZadoSize = 150;

/// The height of «زاد» under him, shared the same way.
const double kSplashNameHeight = 44;

/// How many times the hand waves over [kSplashDuration].
const int _waves = 4;

/// Zado before any account or store is read: always the bare classic one.
class _BareAccessory extends OrbAccessoryController {
  @override
  OrbAccessory build() => OrbAccessory.none;
}

/// The splash's Zado: bare, one hand raised. At [waving] 0 and [animated]
/// off he is the native splash's picture.
class SplashZado extends StatelessWidget {
  /// Creates him.
  const new({this.waving = 0, this.animated = false, super.key});

  /// The wave's phase, in cycles.
  final double waving;

  /// Whether he breathes and blinks.
  final bool animated;

  @override
  Widget build(BuildContext context) => ProviderScope(
    overrides: [orbAccessoryProvider.overrideWith(_BareAccessory.new)],
    child: ExcludeSemantics(
      child: CompanionOrb(
        size: kSplashZadoSize,
        animated: animated,
        waving: waving,
        look: const CompanionLook(),
        occasion: OrbOccasion.none,
      ),
    ),
  );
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
    final still = MediaQuery.disableAnimationsOf(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _finish,
      child: Scaffold(
        body: DecoratedBox(
          decoration: BoxDecoration(gradient: ZadColors.canvas),
          child: AnimatedBuilder(
            animation: _c,
            // Zado and the word sit dead centre, as the native splash draws
            // them; the two lines sit at the bottom, as its branding does.
            builder: (context, _) => Column(
              children: <Widget>[
                const Spacer(),
                SplashZado(
                  key: const ValueKey('splash_zado'),
                  waving: still ? 0 : _c.value * _waves,
                  animated: !still,
                ),
                SizedBox(
                  height: kSplashNameHeight,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: _wordmark(l.appTitle, primary),
                  ),
                ),
                Expanded(
                  child: SafeArea(
                    top: false,
                    minimum: const EdgeInsets.only(bottom: ZadSpacing.xl),
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: SingleChildScrollView(
                        child: Column(
                          children: <Widget>[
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
                              ZadType.bodyMedium.copyWith(
                                color: ZadColors.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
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
