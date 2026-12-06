/// The sugar page's stage: Zado holding a painted glucose meter. The meter's
/// screen shows the latest real reading («—» when there is none), its strip
/// port glows and a drop bobs over it. A tap on the meter «measures» (a short
/// run of dots, the drop falls, then the screen shows the real reading); a tap
/// on Zado answers by the reading's band against the patient's own limits
/// ([dangerOf], never a default limit); a long press opens the add-reading
/// flow. Each answer is one short line, and never advice.
///
/// Three CustomPaint layers (backdrop, meter, thumb) over two controllers (a
/// slow loop and a short reaction), so a frame rebuilds nothing. Under reduced
/// motion (`MediaQuery.disableAnimations`) it holds one still frame and a tap
/// only shows the line.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/companion/application/companion_controller.dart';
import 'package:zad/shared/companion/domain/companion_catalog.dart';
import 'package:zad/shared/glucose/domain/glucose.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';
import 'package:zad/shared/worlds/world_scene.dart';

// Illustrative one-off colours (a scene, not a shared component).
const Color _body = Color(0xFF3B3F46);
const Color _screenOff = Color(0xFFDDF3E4);
const Color _strip = Color(0xFFF0D9A8);
const Color _dropRed = Color(0xFFE5473C);
const Color _skin = Color(0xFF9BE3C0);
const Color _screenInk = Color(0xFF14352A);
const Color _amber = Color(0xFFF59E0B);

/// Which side of the patient's own limits the latest reading is on.
enum GlucoseBand {
  /// No reading yet.
  none,

  /// A reading, but no limits (or no unit) set: nothing to compare with.
  unset,

  /// Inside the patient's limits.
  inRange,

  /// At or under the low limit.
  low,

  /// At or over the high limit.
  high,
}

/// The band of [latest] by the existing rule, [dangerOf].
GlucoseBand glucoseBandOf(GlucoseReading? latest, GlucoseSettings settings) {
  if (latest == null) return GlucoseBand.none;
  if (settings.unit == null ||
      (settings.low == null && settings.high == null)) {
    return GlucoseBand.unset;
  }
  return switch (dangerOf(latest.value, latest.unit, settings)) {
    GlucoseDanger.low => GlucoseBand.low,
    GlucoseDanger.high => GlucoseBand.high,
    null => GlucoseBand.inRange,
  };
}

bool _neutral(GlucoseBand b) => b == GlucoseBand.none || b == GlucoseBand.unset;

Color _bandColor(GlucoseBand b) => switch (b) {
  GlucoseBand.inRange => ZadColors.green600,
  GlucoseBand.high => _amber,
  GlucoseBand.low => ZadColors.terracottaRust,
  GlucoseBand.none || GlucoseBand.unset => ZadColors.mintGlow,
};

/// What Zado is doing in answer to a tap.
enum _Reaction { none, measure, happy, concerned }

/// The meter's hit box in design units.
const Rect kGlucoseMeterBox = Rect.fromLTWH(236, 64, 112, 136);

/// Zado's hit box in design units.
const Rect kGlucoseZadoBox = Rect.fromLTWH(80, 28, 170, 170);

/// The stage.
class GlucoseScene extends ConsumerStatefulWidget {
  /// Creates it. [latest] is the page's newest reading (null when none).
  const new({
    required this.latest,
    required this.settings,
    this.onAdd,
    this.onOpenAlert,
    super.key,
  });

  /// The newest reading.
  final GlucoseReading? latest;

  /// The patient's own settings (the limits).
  final GlucoseSettings settings;

  /// Opens the page's add-reading flow (a long press on Zado).
  final VoidCallback? onAdd;

  /// Opens the page's alert screen for a high or low reading.
  final VoidCallback? onOpenAlert;

  @override
  ConsumerState<GlucoseScene> createState() => _GlucoseSceneState();
}

class _GlucoseSceneState extends ConsumerState<GlucoseScene>
    with TickerProviderStateMixin {
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 6400),
  );
  late final AnimationController _react = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  Timer? _lineTimer;
  _Reaction _reaction = _Reaction.none;
  String? _said;
  bool _canOpen = false;
  int _blink = 0;
  int _jump = 0;

  GlucoseBand get _band => glucoseBandOf(widget.latest, widget.settings);

  bool get _still => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_still) {
      _loop
        ..stop()
        ..value = 0.25;
      _react.stop();
    } else if (!_loop.isAnimating) {
      _loop.repeat();
    }
  }

  @override
  void dispose() {
    _lineTimer?.cancel();
    _loop.dispose();
    _react.dispose();
    super.dispose();
  }

  void _say(_Reaction kind, String line, {bool canOpen = false}) {
    unawaited(HapticFeedback.lightImpact());
    final still = _still;
    setState(() {
      // A still frame never plays a reaction, so the screen keeps its number.
      _reaction = still ? _Reaction.none : kind;
      _said = line;
      _canOpen = canOpen;
      _blink++;
      if (kind == _Reaction.happy && !still) _jump++;
    });
    if (!still) _react.forward(from: 0);
    _lineTimer?.cancel();
    _lineTimer = Timer(Duration(milliseconds: canOpen ? 6500 : 3600), () {
      if (!mounted) return;
      setState(() {
        _said = null;
        _canOpen = false;
        _reaction = _Reaction.none;
      });
    });
  }

  void _pokeMeter() {
    final l = context.l10n;
    final r = widget.latest;
    _say(
      _Reaction.measure,
      r == null ? l.glSceneNone : l.glSceneMeasured(r.shown),
    );
  }

  void _pokeZado() {
    final l = context.l10n;
    final open = widget.onOpenAlert != null;
    switch (_band) {
      case GlucoseBand.none:
        _say(_Reaction.none, l.glSceneNone);
      case GlucoseBand.unset:
        _say(_Reaction.none, l.glSceneNoLimits);
      case GlucoseBand.inRange:
        _say(_Reaction.happy, l.glSceneInRange);
      case GlucoseBand.low:
        _say(_Reaction.concerned, l.glPastLow, canOpen: open);
      case GlucoseBand.high:
        _say(_Reaction.concerned, l.glPastHigh, canOpen: open);
    }
  }

  void _longPress() {
    unawaited(HapticFeedback.lightImpact());
    widget.onAdd?.call();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final still = _still;
    final latest = widget.latest;
    final band = _band;
    final look = ref.watch(companionLookProvider) ?? const CompanionLook();
    final readingLabel = latest == null
        ? l.glSceneLabelNone
        : l.glSceneLabelReading(latest.shown);
    final number = latest == null ? '—' : formatHealthNumber(latest.value);
    return LayoutBuilder(
      builder: (context, c) {
        final s = c.maxWidth / kWorldSceneSize.width;
        Rect px(Rect r) =>
            Rect.fromLTWH(r.left * s, r.top * s, r.width * s, r.height * s);
        final zado = px(kGlucoseZadoBox);
        final meter = px(kGlucoseMeterBox);
        final lineColor = _neutral(band)
            ? ZadColors.green600
            : _bandColor(band);
        return Directionality(
          textDirection: TextDirection.ltr,
          child: SizedBox(
            width: c.maxWidth,
            height: kWorldSceneSize.height * s,
            child: Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: ScaledScene(
                          _BackdropPainter(_bandColor(band)),
                          s,
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned.fromRect(
                  rect: zado,
                  child: Semantics(
                    button: true,
                    label: '${l.glSceneZadoLabel}. $readingLabel',
                    hint: widget.onAdd == null ? null : l.glSceneHint,
                    excludeSemantics: true,
                    onTap: _pokeZado,
                    onLongPress: widget.onAdd == null ? null : _longPress,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _pokeZado,
                      onLongPress: widget.onAdd == null ? null : _longPress,
                      child: IgnorePointer(
                        child: CompanionOrb(
                          look: look,
                          state: switch (_reaction) {
                            _Reaction.happy => CompanionState.happy,
                            _Reaction.concerned => CompanionState.sad,
                            _ => CompanionState.idle,
                          },
                          size: zado.width,
                          animated: !still,
                          blinkTrigger: _blink,
                          jumpTrigger: _jump,
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: IgnorePointer(
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: ScaledScene(
                            _MeterPainter(
                              _loop,
                              react: _react,
                              reaction: _reaction,
                              number: number,
                              unit: latest?.unit.label,
                              band: band,
                            ),
                            s,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned.fromRect(
                  rect: meter,
                  child: Semantics(
                    button: true,
                    label: '${l.glSceneMeterLabel}. $readingLabel',
                    excludeSemantics: true,
                    onTap: _pokeMeter,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _pokeMeter,
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: IgnorePointer(
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: ScaledScene(
                            _ThumbPainter(
                              _react,
                              on: _reaction == _Reaction.happy,
                              color: _bandColor(band),
                            ),
                            s,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (_said != null)
                  Positioned(
                    left: ZadSpacing.sm,
                    right: ZadSpacing.sm,
                    top: 0,
                    child: Directionality(
                      textDirection: Directionality.of(context),
                      child: Semantics(
                        liveRegion: true,
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 320),
                            child: DecoratedBox(
                              key: const ValueKey<String>('glucose-line'),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: lineColor),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(ZadSpacing.sm),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: <Widget>[
                                    Text(
                                      _said!,
                                      style: ZadType.labelMedium.copyWith(
                                        color: ZadColors.ink,
                                      ),
                                    ),
                                    if (_canOpen)
                                      Align(
                                        alignment:
                                            AlignmentDirectional.centerEnd,
                                        child: TextButton(
                                          style: TextButton.styleFrom(
                                            minimumSize: const Size(44, 44),
                                          ),
                                          onPressed: widget.onOpenAlert,
                                          child: Text(l.glSceneOpenAlert),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// The glow behind the pair, in the band's colour.
class _BackdropPainter extends CustomPainter {
  const new(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    paintWorldGround(canvas, ZadColors.green800);
    const c = Offset(215, 120);
    canvas.drawCircle(
      c,
      112,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            color.withValues(alpha: 0.28),
            color.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: c, radius: 112)),
    );
  }

  @override
  bool shouldRepaint(_BackdropPainter old) => old.color != color;
}

/// The meter in Zado's hand: body, glowing screen with the real number, strip
/// port and the bobbing drop.
class _MeterPainter extends CustomPainter {
  new(
    this.loop, {
    required this.react,
    required this.reaction,
    required this.number,
    required this.unit,
    required this.band,
  }) : super(repaint: Listenable.merge(<Listenable>[loop, react]));

  final Animation<double> loop;
  final Animation<double> react;
  final _Reaction reaction;

  /// The real reading, or «—».
  final String number;
  final String? unit;
  final GlucoseBand band;

  static RRect _rr(Rect r, double radius) =>
      RRect.fromRectAndRadius(r, Radius.circular(radius));

  @override
  void paint(Canvas canvas, Size size) {
    final t = loop.value;
    final measuring = reaction == _Reaction.measure;
    final r = measuring ? react.value : 1.0;
    final sway = worldBob(t, amplitude: 1.6);
    canvas
      ..save()
      ..translate(kGlucoseMeterBox.left, kGlucoseMeterBox.top + sway)
      ..rotate(worldBob(t, amplitude: 0.025));

    // The strip, sticking out of the port; it lights while measuring.
    final stripBox = _rr(const Rect.fromLTWH(46, 2, 20, 38), 4);
    canvas.drawRRect(stripBox, Paint()..color = _strip);
    if (measuring && r > 0.2 && r < 0.95) {
      canvas.drawRRect(
        stripBox,
        Paint()
          ..color = _dropRed.withValues(
            alpha: 0.35 + 0.35 * worldTwinkle(r * 3),
          )
          ..maskFilter = const MaskFilter.blur(BlurStyle.outer, 5),
      );
    }
    canvas
      ..drawRRect(
        _rr(const Rect.fromLTWH(0, 28, 112, 108), 20),
        Paint()..color = _body,
      )
      ..drawRRect(
        _rr(const Rect.fromLTWH(38, 24, 36, 10), 4),
        Paint()..color = const Color(0xFF23262B),
      );
    // The screen, with a soft pulsing glow.
    final screen = _rr(const Rect.fromLTWH(12, 46, 88, 54), 10);
    canvas
      ..drawRRect(
        screen,
        Paint()
          ..color = _bandColor(band)
              .withValues(alpha: 0.35 + 0.25 * worldTwinkle(t))
          ..maskFilter = const MaskFilter.blur(BlurStyle.outer, 6),
      )
      ..drawRRect(screen, Paint()..color = _screenOff);
    // The number: dots while measuring, then the real reading.
    final dots = measuring && r < 0.62;
    paintWorldText(
      canvas,
      dots ? '•' * (((r * 24).floor() % 3) + 1) : number,
      const Offset(56, 66),
      size: dots ? 22 : (number.length > 4 ? 20 : 26),
      color: _screenInk,
    );
    if (unit != null && !dots) {
      paintWorldText(
        canvas,
        unit!,
        const Offset(56, 88),
        size: 10,
        color: _screenInk.withValues(alpha: 0.7),
      );
    }
    // The band's LED, never lit without a real reading and limits.
    if (!_neutral(band) && !dots) {
      canvas.drawCircle(
        const Offset(90, 54),
        3.5,
        Paint()..color = _bandColor(band),
      );
    }
    canvas
      ..drawCircle(
        const Offset(36, 118),
        8,
        Paint()..color = const Color(0xFF555A63),
      )
      ..drawCircle(
        const Offset(76, 118),
        8,
        Paint()..color = const Color(0xFF555A63),
      );

    // The drop: bobs over the port, or falls onto the strip while measuring.
    double dy;
    var alpha = 1.0;
    if (measuring && r < 0.5) {
      dy = -22 + (r / 0.35).clamp(0.0, 1.0) * 22;
      alpha = r < 0.35 ? 1 : (1 - (r - 0.35) / 0.15).clamp(0.0, 1.0);
    } else {
      dy = -16 + worldBob(t, amplitude: 3.5);
      if (measuring) alpha = ((r - 0.5) / 0.2).clamp(0.0, 1.0);
    }
    const dx = 56.0;
    canvas
      ..drawPath(
        Path()
          ..moveTo(dx, dy - 8)
          ..cubicTo(dx + 7, dy, dx + 6, dy + 7, dx, dy + 7)
          ..cubicTo(dx - 6, dy + 7, dx - 7, dy, dx, dy - 8),
        Paint()..color = _dropRed.withValues(alpha: alpha),
      )
      ..restore()
      // The hand holding it.
      ..drawCircle(
        Offset(kGlucoseMeterBox.left + 2, kGlucoseMeterBox.top + 84 + sway),
        13,
        Paint()..color = _skin,
      );
  }

  @override
  bool shouldRepaint(_MeterPainter old) =>
      old.reaction != reaction ||
      old.number != number ||
      old.unit != unit ||
      old.band != band;
}

/// A thumbs-up that pops by Zado when the reading is in range.
class _ThumbPainter extends CustomPainter {
  new(this.react, {required this.on, required this.color})
    : super(repaint: react);

  final Animation<double> react;
  final bool on;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (!on) return;
    final r = react.value;
    if (r <= 0 || r >= 0.97) return;
    final pop = Curves.easeOutBack.transform((r / 0.35).clamp(0.0, 1.0));
    final fade = r < 0.8 ? 1.0 : ((1 - r) / 0.2).clamp(0.0, 1.0);
    final p = Paint()..color = color.withValues(alpha: fade);
    canvas
      ..save()
      ..translate(88, 70 - 8 * math.sin(r * math.pi))
      ..scale(pop)
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-12, 2, 24, 18),
          const Radius.circular(5),
        ),
        p,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-5, -14, 9, 20),
          const Radius.circular(4.5),
        ),
        p,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_ThumbPainter old) => old.on != on || old.color != color;
}
