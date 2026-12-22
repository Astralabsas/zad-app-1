/// The drawn house of «بيت حي»: sky, roof, six rooms, the garden and Zado,
/// who walks to the room that needs someone; drawn in a fixed 374x520 design
/// space and scaled to the width. Design x is absolute, so the house is the
/// same in RTL and LTR; only text is directional.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';
import 'package:zad/shared/worlds/art/art_item_match.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';

/// The design canvas.
const Size kHouseDesign = Size(374, 520);

/// What the sky looks like.
enum HouseSky {
  /// Daylight.
  day,

  /// Dawn and dusk.
  sunset,

  /// Dark, with lit windows.
  night;

  /// The colour at its very top.
  Color get zenith => Color(switch (this) {
    day => 0xFF8FD0EE,
    sunset => 0xFF8E7CC3,
    night => 0xFF0E1A3A,
  });

  /// The sky at [hour] (0..23, local).
  static HouseSky at(int hour) => switch (hour) {
    >= 7 && < 17 => day,
    5 || 6 || 17 || 18 => sunset,
    _ => night,
  };
}

/// One thing in the house that can be opened.
class HouseRoom {
  /// Creates one. [onTap] may return the Future of the screen it opens.
  const new({
    required this.id,
    required this.name,
    required this.onTap,
    this.status = '',
  });

  /// office, salon, health, kitchen, shopping, garage, garden, attic.
  final String id;

  /// Written on the wall.
  final String name;

  /// The live line under it.
  final String status;

  /// Opens the room.
  final Object? Function() onTap;
}

/// Where each room is, in design units.
const Map<String, Rect> _rects = <String, Rect>{
  'office': Rect.fromLTWH(24, 206, 112, 106),
  'salon': Rect.fromLTWH(140, 206, 118, 106),
  'health': Rect.fromLTWH(262, 206, 88, 106),
  'kitchen': Rect.fromLTWH(24, 316, 138, 108),
  'shopping': Rect.fromLTWH(166, 316, 86, 108),
  'garage': Rect.fromLTWH(256, 316, 94, 108),
  'garden': Rect.fromLTWH(8, 436, 118, 80),
};

/// The attic window's hit area: 60 design units stays over 48px at 320 wide.
const Rect _attic = Rect.fromLTWH(157, 142, 60, 60);

/// Where Zado stands when no room needs him.
const Rect _zadoHome = Rect.fromLTWH(157, 425, 86, 86);

/// Zado inside [room]: bottom corner, under the name and status lines.
Rect _zadoIn(Rect room) =>
    Rect.fromLTWH(room.right - 58, room.bottom - 56, 58, 58);

/// What Zado calls the customer to.
class HouseCall {
  /// Creates one.
  const new({required this.line, this.room, this.open});

  /// In his bubble.
  final String line;

  /// The room he walks to; null when it has none.
  final String? room;

  /// What the bubble opens when there is no [room].
  final Object? Function()? open;
}

/// The house.
class HouseScene extends StatefulWidget {
  /// Creates it.
  const new({
    required this.rooms,
    required this.sky,
    required this.askLabel,
    required this.onAsk,
    this.pose = CompanionState.happy,
    this.header,
    this.call,
    this.onZado,
    this.zadoLabel,
    this.seated = 0,
    this.fridge = const <(String, String?)>[],
    super.key,
  });

  /// How many of the family sit on the sofa (at most 4 are drawn).
  final int seated;

  /// (name, category) of what is in the pantry; at most 6 are drawn.
  final List<(String, String?)> fridge;

  /// A tap on Zado himself, said by [zadoLabel]; without them it is [onAsk].
  final VoidCallback? onZado;

  /// What TalkBack says on Zado when [onZado] is set.
  final String? zadoLabel;

  /// The one thing that needs the customer; null on a calm day.
  final HouseCall? call;

  /// By id; a room left out is drawn but cannot be opened.
  final List<HouseRoom> rooms;

  /// The sky.
  final HouseSky sky;

  /// «محتاج حاجة؟».
  final String askLabel;

  /// Talk to زاد.
  final VoidCallback? onAsk;

  /// Zado's mood.
  final CompanionState pose;

  /// Laid over the sky; with it the house has square edges.
  final Widget? header;

  @override
  State<HouseScene> createState() => _HouseSceneState();
}

class _HouseSceneState extends State<HouseScene> with TickerProviderStateMixin {
  static const Duration _walk = Duration(milliseconds: 420);

  late final AnimationController _zoom = AnimationController(
    vsync: this,
    duration: _walk,
  );
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  Offset _focus = Offset.zero;
  bool _busy = false;

  /// The room being entered; Zado goes there.
  String? _visit;

  /// The room that is calling, when it can be opened.
  HouseRoom? get _needy {
    for (final room in widget.rooms) {
      if (room.id == widget.call?.room) return room;
    }
    return null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPulse();
  }

  @override
  void didUpdateWidget(HouseScene oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncPulse();
  }

  // Only a room in need pulses, and never with motion off.
  void _syncPulse() {
    if (_needy != null && !MediaQuery.disableAnimationsOf(context)) {
      if (!_pulse.isAnimating) _pulse.repeat(reverse: true);
    } else {
      _pulse
        ..stop()
        ..value = 1;
    }
  }

  @override
  void dispose() {
    _zoom.dispose();
    _pulse.dispose();
    super.dispose();
  }

  Future<void> _enter(HouseRoom room, Rect rect) async {
    if (_busy) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      room.onTap();
      return;
    }
    _busy = true;
    setState(() {
      _focus = rect.center;
      _visit = room.id;
    });
    await _zoom.forward();
    if (!mounted) return;
    final opened = room.onTap();
    _busy = false;
    // A pushed screen completes when it is popped: zoom back out then.
    if (opened is Future) await opened;
    if (!mounted) return;
    setState(() => _visit = null);
    await _zoom.reverse();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final s = constraints.maxWidth / kHouseDesign.width;
        Widget at(Rect r, Widget child) => Positioned(
          left: r.left * s,
          top: r.top * s,
          width: r.width * s,
          height: r.height * s,
          child: child,
        );
        final needy = _needy;
        final needRect = needy == null ? null : _rects[needy.id]!;
        final call = widget.call;
        final goal = _visit ?? needy?.id;
        final goalRect = _rects[goal] ?? (goal == 'attic' ? _attic : null);
        // The need bubble stays in the strip under the house, its tail
        // toward the room.
        final bubble = needRect == null
            ? const Rect.fromLTWH(242, 438, 120, 58)
            : Rect.fromLTWH(
                (needRect.center.dx - 105).clamp(132, 154),
                436,
                210,
                62,
              );
        // The shell's header floats over the page: ours starts below it, and
        // the sky grows by as much so the greeting stays off the roof.
        final top = widget.header == null
            ? 0.0
            : MediaQuery.paddingOf(context).top;
        final scene = Stack(
          children: <Widget>[
            Positioned.fill(
              child: ExcludeSemantics(
                child: CustomPaint(
                  painter: _HousePainter(
                    widget.sky,
                    seated: widget.seated.clamp(0, 4),
                    tailX: needRect?.center.dx.clamp(
                      bubble.left + 18,
                      bubble.right - 18,
                    ),
                  ),
                ),
              ),
            ),
            for (final (art, x, y, size) in _icons)
              at(
                Rect.fromLTWH(x, y, size, size),
                IgnorePointer(child: ZadArt.icon(art, size: size * s)),
              ),
            at(
              const Rect.fromLTWH(122, 360, 24, 24),
              IgnorePointer(
                child: ZadArt.product(ZadProductArt.tomato, size: 24 * s),
              ),
            ),
            for (final (i, (name, category)) in widget.fridge.take(6).indexed)
              at(
                Rect.fromLTWH(
                  33.0 + 17 * (i % 2),
                  362.0 + 18 * (i ~/ 2),
                  15,
                  15,
                ),
                IgnorePointer(
                  key: ValueKey<String>('house-fridge-$i'),
                  child: ExcludeSemantics(
                    child: zadItemArt(name, category: category, size: 15 * s),
                  ),
                ),
              ),
            for (final room in widget.rooms)
              if (_rects[room.id] case final Rect r)
                at(r, _wall(room, r, s))
              else
                at(_attic, _window(room)),
            if (needRect != null)
              at(
                needRect,
                IgnorePointer(
                  key: const ValueKey<String>('house-need-glow'),
                  child: FadeTransition(
                    opacity: Tween<double>(begin: .3, end: 1).animate(_pulse),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: const Color(0xFFF2A31B),
                          width: 4 * s,
                        ),
                        boxShadow: const <BoxShadow>[
                          BoxShadow(
                            color: Color(0x66FFB52E),
                            blurRadius: 8,
                            blurStyle: BlurStyle.outer,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            // With no need it is Zado's own words, and he carries the label.
            if (call != null)
              at(bubble, _needBubble(call, needy, needRect, s))
            else if (_visit == null)
              at(
                bubble,
                widget.onZado == null
                    ? ExcludeSemantics(child: _askBubble(s))
                    : Semantics(
                        button: true,
                        label: widget.askLabel,
                        onTap: widget.onAsk,
                        excludeSemantics: true,
                        child: _askBubble(s),
                      ),
              ),
            _zado(s, goalRect == null ? _zadoHome : _zadoIn(goalRect)),
          ],
        );
        return ClipRRect(
          borderRadius: BorderRadius.circular(widget.header == null ? 28 : 0),
          child: SizedBox(
            width: constraints.maxWidth,
            height: kHouseDesign.height * s + top,
            child: Stack(
              children: <Widget>[
                if (top > 0)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: top + 1,
                    child: ColoredBox(color: widget.sky.zenith),
                  ),
                Positioned.fill(
                  top: top,
                  child: AnimatedBuilder(
                    animation: _zoom,
                    child: scene,
                    builder: (context, child) => Transform.scale(
                      scale:
                          1 +
                          2.2 * Curves.easeInOutCubic.transform(_zoom.value),
                      alignment: FractionalOffset(
                        _focus.dx / kHouseDesign.width,
                        _focus.dy / kHouseDesign.height,
                      ),
                      child: child,
                    ),
                  ),
                ),
                if (widget.header != null)
                  Positioned(
                    top: top,
                    left: 0,
                    right: 0,
                    child: widget.header!,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _wall(HouseRoom room, Rect r, double s) {
    final garden = room.id == 'garden';
    // One line each; a long one shrinks instead of spilling off the wall.
    Widget line(String text, double height, TextStyle style) => SizedBox(
      height: height * s,
      width: double.infinity,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.topStart,
        child: Text(text, maxLines: 1, style: style),
      ),
    );
    return Semantics(
      button: true,
      label: '${room.name}, ${room.status}',
      onTap: () => _enter(room, r),
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: ValueKey<String>('house-room-${room.id}'),
          borderRadius: BorderRadius.circular(garden ? 20 * s : 0),
          onTap: () => _enter(room, r),
          child: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              // The garden's tree stands on its left in both directions.
              garden && Directionality.of(context) == TextDirection.ltr
                  ? 54 * s
                  : 8 * s,
              5 * s,
              garden && Directionality.of(context) == TextDirection.rtl
                  ? 54 * s
                  : 8 * s,
              0,
            ),
            child: Align(
              alignment: Alignment.topCenter,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  line(
                    room.name,
                    21,
                    ZadType.labelLarge.copyWith(
                      fontSize: 14 * s,
                      height: 1.35,
                      fontWeight: FontWeight.w800,
                      color: garden
                          ? const Color(0xFF1F4423)
                          : const Color(0xFF2A2117),
                    ),
                  ),
                  line(
                    room.status,
                    19,
                    ZadType.labelSmall.copyWith(
                      fontSize: 12.5 * s,
                      height: 1.35,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF4F4334),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _window(HouseRoom room) => Semantics(
    button: true,
    label: room.name,
    onTap: () => _enter(room, _attic),
    excludeSemantics: true,
    child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: ValueKey<String>('house-room-${room.id}'),
        customBorder: const CircleBorder(),
        onTap: () => _enter(room, _attic),
      ),
    ),
  );

  Widget _zado(double s, Rect r) => AnimatedPositioned(
    key: const ValueKey<String>('house-zado'),
    duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : _walk,
    curve: Curves.easeInOutCubic,
    left: r.left * s,
    top: r.top * s,
    width: r.width * s,
    height: r.height * s,
    child: Semantics(
      button: true,
      label: widget.zadoLabel ?? widget.askLabel,
      onTap: widget.onZado ?? widget.onAsk,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: const ValueKey<String>('house-ask'),
          customBorder: const CircleBorder(),
          onTap: widget.onZado ?? widget.onAsk,
          child: IgnorePointer(
            child: FittedBox(
              child: Padding(
                padding: EdgeInsets.all(3 * s),
                child: CompanionOrb(state: widget.pose, size: 80 * s),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _askBubble(double s) => _bubble(
    s,
    const ValueKey<String>('house-ask-bubble'),
    widget.askLabel,
    widget.onAsk,
  );

  Widget _needBubble(HouseCall call, HouseRoom? room, Rect? r, double s) {
    void open() => room == null ? call.open?.call() : _enter(room, r!);
    return Semantics(
      button: true,
      label: call.line,
      onTap: open,
      excludeSemantics: true,
      child: _bubble(s, const ValueKey<String>('house-need'), call.line, open),
    );
  }

  Widget _bubble(double s, Key key, String text, VoidCallback? onTap) =>
      Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14 * s),
        child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(14 * s),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 10 * s),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  text,
                  style: ZadType.labelLarge.copyWith(
                    fontSize: 14 * s,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF23201A),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

/// The drawings standing in the rooms: (art, x, y, side).
const List<(ZadIconArt, double, double, double)> _icons =
    <(ZadIconArt, double, double, double)>[
      (ZadIconArt.bolt, 171, 156, 32),
      (ZadIconArt.jar, 40, 250, 34),
      (ZadIconArt.chart, 80, 252, 32),
      (ZadIconArt.pill, 276, 260, 28),
      (ZadIconArt.drop, 309, 260, 26),
      (ZadIconArt.pot, 78, 350, 34),
      (ZadIconArt.cart, 212, 378, 38),
      (ZadIconArt.car, 276, 368, 52),
      (ZadIconArt.tree, 12, 446, 56),
      (ZadIconArt.beads, 74, 482, 30),
    ];

class _HousePainter extends CustomPainter {
  new(this.sky, {required this.seated, this.tailX});

  final HouseSky sky;
  final int seated;

  /// Where the need bubble's tail points up; null for Zado's own bubble.
  final double? tailX;

  @override
  bool shouldRepaint(_HousePainter old) =>
      old.sky != sky || old.seated != seated || old.tailX != tailX;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / kHouseDesign.width);
    final night = sky == HouseSky.night;

    Paint fill(int argb) => Paint()..color = Color(argb);
    Paint line(int argb, double width) => Paint()
      ..color = Color(argb)
      ..strokeWidth = width
      ..style = PaintingStyle.stroke;
    void box(
      double x,
      double y,
      double w,
      double h,
      int argb, [
      double r = 0,
    ]) => canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
      fill(argb),
    );
    void circle(double x, double y, double r, int argb) =>
        canvas.drawCircle(Offset(x, y), r, fill(argb));
    Paint vertical(Rect r, List<Color> colors, [List<double>? stops]) =>
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: colors,
            stops: stops,
          ).createShader(r);

    // Sky.
    const all = Rect.fromLTWH(0, 0, 374, 520);
    canvas.drawRect(
      all,
      vertical(
        all,
        switch (sky) {
          HouseSky.day => const <Color>[Color(0xFF8FD0EE), Color(0xFFFFE9C7)],
          HouseSky.sunset => const <Color>[
            Color(0xFF8E7CC3),
            Color(0xFFFFB877),
          ],
          HouseSky.night => const <Color>[Color(0xFF0E1A3A), Color(0xFF38507E)],
        },
        const <double>[0, .75],
      ),
    );
    if (night) {
      for (final (x, y, r) in const <(double, double, double)>[
        (30, 92, 1.4),
        (70, 128, 1),
        (112, 84, 1.2),
        (150, 112, .9),
        (232, 90, 1.1),
        (338, 140, 1.3),
        (44, 168, .9),
        (356, 196, 1),
      ]) {
        circle(x, y, r, 0xCCFFFFFF);
      }
      circle(92, 140, 30, 0x22FFF3C4);
      circle(92, 140, 17, 0xFFFFF3C4);
      circle(100, 134, 15, 0xFF1C2A52);
    } else {
      if (sky == HouseSky.sunset) circle(78, 150, 22, 0xFFFFD27A);
      canvas.drawPath(
        Path()
          ..moveTo(258, 112)
          ..cubicTo(244, 112, 246, 94, 262, 95)
          ..cubicTo(264, 80, 282, 76, 289, 88)
          ..cubicTo(302, 79, 320, 88, 317, 100)
          ..cubicTo(331, 99, 332, 112, 317, 112)
          ..close(),
        fill(sky == HouseSky.day ? 0xB3FFFFFF : 0x80FFF1E0),
      );
    }

    // Hills.
    canvas
      ..drawPath(
        Path()
          ..moveTo(0, 330)
          ..quadraticBezierTo(90, 260, 190, 296)
          ..quadraticBezierTo(290, 332, 374, 266)
          ..lineTo(374, 520)
          ..lineTo(0, 520)
          ..close(),
        fill(night ? 0xFF2C4A48 : 0xFFB7DDB8),
      )
      ..drawPath(
        Path()
          ..moveTo(0, 408)
          ..quadraticBezierTo(120, 374, 374, 400)
          ..lineTo(374, 520)
          ..lineTo(0, 520)
          ..close(),
        fill(night ? 0xFF1F3A34 : 0xFF8CC58D),
      );

    // Chimney, roof, attic window.
    box(276, 116, 26, 56, 0xFFA3441D);
    box(271, 110, 36, 10, 0xFF7F3415, 3);
    const roof = Rect.fromLTWH(10, 108, 354, 98);
    canvas
      ..drawPath(
        Path()
          ..moveTo(10, 206)
          ..lineTo(187, 108)
          ..lineTo(364, 206)
          ..close(),
        vertical(roof, const <Color>[Color(0xFFE07A4B), Color(0xFFB94E22)]),
      )
      ..drawPath(
        Path()
          ..moveTo(187, 108)
          ..lineTo(364, 206)
          ..lineTo(324, 206)
          ..lineTo(187, 130)
          ..close(),
        fill(0x18000000),
      );
    // Roof tiles, clipped to the slope by their own lengths.
    for (var y = 146.0; y < 206; y += 20) {
      final half = (y - 108) * 177 / 98 - 6;
      canvas.drawLine(
        Offset(187 - half, y),
        Offset(187 + half, y),
        line(0x14000000, 1.5),
      );
    }
    if (night) circle(187, 172, 38, 0x44FFD873);
    circle(187, 172, 25, night ? 0xFFFFDF8A : 0xFFFFF3D6);
    canvas.drawCircle(const Offset(187, 172), 25, line(0xFF8C3A17, 5));

    // The walls.
    box(20, 202, 334, 226, 0xFFFFF6E5);
    for (final (id, color) in const <(String, int)>[
      ('office', 0xFFDDEFE4),
      ('salon', 0xFFFBDDEA),
      ('health', 0xFFE2DEF7),
      ('kitchen', 0xFFFFE0C4),
      ('shopping', 0xFFD7E8FB),
      ('garage', 0xFFE3E6E8),
    ]) {
      final r = _rects[id]!;
      canvas.drawRect(r, fill(color));
      box(r.left, r.bottom - 9, r.width, 9, 0x1C000000);
      if (night) {
        // A lamp on in every room.
        final glow = Rect.fromCircle(center: r.center, radius: r.width * .55);
        canvas
          ..save()
          ..clipRect(r)
          ..drawRect(
            r,
            Paint()
              ..shader = const RadialGradient(
                colors: <Color>[Color(0x66FFC44D), Color(0x00FFC44D)],
              ).createShader(glow),
          )
          ..restore();
      }
    }

    // Office: a desk.
    box(36, 284, 84, 6, 0xFF8A5A2B, 3);
    box(41.5, 290, 5, 13, 0xFF8A5A2B);
    box(109.5, 290, 5, 13, 0xFF8A5A2B);

    // Living room: a sofa; who is online sits on it.
    canvas.drawPath(
      Path()
        ..moveTo(152, 302)
        ..lineTo(152, 282)
        ..quadraticBezierTo(152, 268, 164, 268)
        ..lineTo(234, 268)
        ..quadraticBezierTo(246, 268, 246, 282)
        ..lineTo(246, 302)
        ..close(),
      fill(0xFFB2358F),
    );
    void person(double x, int body, int hair) {
      box(x - 13, 270, 26, 22, body, 11);
      circle(x, 262, 10, 0xFFF2C29B);
      canvas.drawArc(
        Rect.fromCircle(center: Offset(x, 261), radius: 10.5),
        3.14,
        3.14,
        true,
        fill(hair),
      );
      circle(x - 3.5, 263, 1.4, 0xFF23201A);
      circle(x + 3.5, 263, 1.4, 0xFF23201A);
      canvas.drawArc(
        Rect.fromCircle(center: Offset(x, 265), radius: 4),
        .5,
        2.1,
        false,
        line(0xFF23201A, 1.2),
      );
    }

    const looks = <(int, int)>[
      (0xFF2F7BD8, 0xFF4A2E1E),
      (0xFFE8833A, 0xFF23201A),
      (0xFF3F9E6A, 0xFF6B3F22),
      (0xFF7A5BC4, 0xFF23201A),
    ];
    const seats = <List<double>>[
      <double>[],
      <double>[199],
      <double>[179, 219],
      <double>[172, 199, 226],
      <double>[166, 188, 210, 232],
    ];
    for (final (i, x) in seats[seated].indexed) {
      person(x, looks[i].$1, looks[i].$2);
    }
    box(162, 280, 34, 18, 0xFFCC5CAD, 4);
    box(201, 280, 34, 18, 0xFFCC5CAD, 4);
    box(158, 302, 5, 5, 0xFF7A2563);
    box(235, 302, 5, 5, 0xFF7A2563);

    // Health: the medicine cabinet.
    box(274, 254, 64, 46, 0xFFFFFFFF, 8);
    canvas.drawLine(
      const Offset(306, 254),
      const Offset(306, 300),
      line(0xFFC9C2EE, 3),
    );

    // Kitchen: fridge and counter.
    box(32, 360, 34, 56, 0xFFE9F1F0, 6);
    canvas
      ..drawLine(
        const Offset(32, 381),
        const Offset(66, 381),
        line(0xFFA9BFBC, 3),
      )
      ..drawLine(
        const Offset(38, 368),
        const Offset(38, 375),
        line(0xFF7F9995, 3),
      )
      ..drawLine(
        const Offset(38, 387),
        const Offset(38, 397),
        line(0xFF7F9995, 3),
      );
    box(72, 388, 84, 28, 0xFFB9622E, 3);
    box(70, 383, 88, 6, 0xFF7F3F18, 3);
    box(113, 394, 2, 18, 0x33000000);

    // Shopping: the front door.
    box(176, 360, 36, 56, 0xFF2F6E56, 5);
    circle(205, 390, 2.5, 0xFFFFE08A);

    // Garage: the shutter.
    box(264, 362, 78, 54, 0xFFC6CDD2);
    for (var y = 376.0; y < 410; y += 14) {
      canvas.drawLine(Offset(264, y), Offset(342, y), line(0xFFAEB7BD, 2));
    }

    // Floors and the outer frame.
    canvas
      ..drawLine(
        const Offset(20, 312),
        const Offset(354, 312),
        line(0xFFB88755, 5),
      )
      ..drawLine(
        const Offset(20, 426),
        const Offset(354, 426),
        line(0xFFB88755, 5),
      )
      // The garden, then the bubble's tail: toward Zado, or up to the room.
      ..drawRRect(
        RRect.fromRectAndRadius(_rects['garden']!, const Radius.circular(20)),
        fill(night ? 0xFFB5D6B4 : 0xFFCFEBC8),
      )
      ..drawPath(
        tailX == null
            ? (Path()
                ..moveTo(246, 472)
                ..lineTo(230, 492)
                ..lineTo(258, 484)
                ..close())
            : (Path()
                ..moveTo(tailX! - 9, 438)
                ..lineTo(tailX!, 424)
                ..lineTo(tailX! + 9, 438)
                ..close()),
        fill(0xFFFFFFFF),
      )
      ..restore();
  }
}
