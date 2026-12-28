/// The drawn house of «بيت حي». The artwork is `assets/house/*.svg` in a fixed
/// 400x652 design space, scaled to the width; the sky is painted behind it and
/// the night, the need outline and Zado go over it. Zado rests on the path,
/// clear of every room, and walks into the one being entered. Design x is
/// absolute, so the house is the same in RTL and LTR; only text is
/// directional.
///
/// The one decorative motion, the old pantry scene's: what stands in the fridge
/// sways a hair and the clouds drift. It holds still with motion off, in a tab
/// that is not showing and once the house is scrolled away.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:zad/core/design/components/zad_idle_motion.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/features/home/presentation/season_header.dart';
import 'package:zad/shared/navigation/tour_keys.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';
import 'package:zad/shared/worlds/domain/family_roster.dart';
import 'package:zad/shared/worlds/presentation/roster_avatar.dart';
import 'package:zad/shared/worlds/world_scene.dart';

/// The design canvas.
const Size kHouseDesign = Size(400, 652);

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

/// Where each room is, in design units (the artwork's own).
const Map<String, Rect> _rects = <String, Rect>{
  'office': Rect.fromLTWH(28, 240, 116, 112),
  'salon': Rect.fromLTWH(150, 240, 130, 112),
  'health': Rect.fromLTWH(286, 240, 86, 112),
  'kitchen': Rect.fromLTWH(28, 360, 146, 118),
  'shopping': Rect.fromLTWH(180, 360, 88, 118),
  'garage': Rect.fromLTWH(274, 360, 98, 118),
  // The tree, and the grass under it where the name stands.
  'garden': Rect.fromLTWH(8, 502, 110, 148),
};

/// The attic window's hit area: 62 design units stays over 48px at 320 wide.
const Rect _attic = Rect.fromLTWH(169, 159, 62, 62);

/// Where Zado stands in each room: the middle of him, under the name plate.
const Map<String, Offset> _spots = <String, Offset>{
  'office': Offset(90, 326),
  'salon': Offset(176, 328),
  'health': Offset(340, 327),
  'kitchen': Offset(110, 448),
  'shopping': Offset(236, 448),
  'garage': Offset(322, 448),
  'garden': Offset(90, 570),
  'attic': Offset(200, 204),
};

/// Where Zado rests: on the path, beside the garden.
const Rect _zadoHome = Rect.fromLTWH(120, 558, 84, 84);

/// The top of the path, under the lower floor: nothing standing on the path
/// rides higher than this.
const double _pathTop = 482;

/// Zado's box in the room [id]; 62 design units stays over 48px at 320 wide.
Rect _zadoIn(String id) =>
    Rect.fromCenter(center: _spots[id]!, width: 62, height: 62);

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
    this.sofa = const <RosterMember>[],
    this.fridge = 0,
    this.goLabel = '',
    this.winter = false,
    super.key,
  });

  /// Snow lies on the ground and the roof, with warm lights along the eaves.
  final bool winter;

  /// The family online now, on the sofa (at most 4 are drawn).
  final List<RosterMember> sofa;

  /// How many things the pantry holds (at most 8 are drawn).
  final int fridge;

  /// The button in Zado's bubble when a room needs someone.
  final String goLabel;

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
  // The world scenes' own loop length.
  late final AnimationController _idle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 6400),
  );
  ScrollPosition? _scroll;
  bool _still = true;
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
    // A covered route mutes the ticker by itself; a hidden tab of an
    // IndexedStack does not, so it is asked here.
    _still =
        MediaQuery.disableAnimationsOf(context) ||
        !ZadIdleMotion.loops ||
        !Visibility.of(context);
    _scroll?.removeListener(_syncIdle);
    _scroll = Scrollable.maybeOf(context)?.position?..addListener(_syncIdle);
    _syncIdle();
  }

  // Scrolled above the screen but still built: no frames for it.
  void _syncIdle() {
    final box = context.findRenderObject();
    final away =
        (_scroll?.pixels ?? 0) > 0 &&
        box is RenderBox &&
        box.attached &&
        box.hasSize &&
        box.localToGlobal(Offset(0, box.size.height)).dy <= 0;
    if (_still || away) {
      _idle
        ..stop()
        ..value = 0;
    } else if (!_idle.isAnimating) {
      _idle.repeat();
    }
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
    _scroll?.removeListener(_syncIdle);
    _idle.dispose();
    _zoom.dispose();
    _pulse.dispose();
    super.dispose();
  }

  // A difference, so a still house sits exactly as drawn.
  double _sway(int i) =>
      worldBob(_idle.value, amplitude: 1.2, phase: i * .13) -
      worldBob(0, amplitude: 1.2, phase: i * .13);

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
        // He goes into a room only as it is being entered. A room that calls
        // shows it by its outline and his card: standing in it, he covered
        // what is drawn there and part of its tap.
        final goal = _visit;
        // The shell's header floats over the page: ours starts below it, and
        // the sky grows by as much so the greeting stays off the roof.
        final top = widget.header == null
            ? 0.0
            : MediaQuery.paddingOf(context).top;
        final sofa = widget.sofa.take(4).toList();
        // Today's house reaches under the floating bar (the body's bottom
        // padding): what stands on the path rides up clear of it, never into
        // a room.
        final floor = widget.header == null
            ? kHouseDesign.height
            : (MediaQuery.sizeOf(context).height -
                      MediaQuery.paddingOf(context).bottom -
                      top) /
                  s;
        Rect onPath(Rect r) => Rect.fromLTWH(
          r.left,
          math.max(_pathTop, math.min(r.top, floor - r.height - 4)),
          r.width,
          r.height,
        );
        Widget art(String name) => SvgPicture.asset('assets/house/$name.svg');
        final scene = Stack(
          children: <Widget>[
            Positioned.fill(
              child: ExcludeSemantics(
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    RepaintBoundary(
                      child: CustomPaint(
                        painter: _SkyPainter(widget.sky, _idle),
                      ),
                    ),
                    art('hills'),
                    if (widget.winter)
                      const CustomPaint(painter: _WinterGroundPainter()),
                    CustomPaint(painter: _DuskPainter(widget.sky)),
                    // Behind the house: it snows outside, never in a room.
                    const WorldSeasonLayer(dark: true, pines: false),
                    art('house'),
                    CustomPaint(painter: _LightsPainter(widget.sky)),
                    if (widget.winter)
                      const CustomPaint(painter: _WinterRoofPainter()),
                  ],
                ),
              ),
            ),
            for (var i = 0; i < widget.fridge && i < 8; i++)
              at(
                _rects['kitchen']!,
                IgnorePointer(
                  key: ValueKey<String>('house-fridge-$i'),
                  child: ExcludeSemantics(
                    child: AnimatedBuilder(
                      animation: _idle,
                      child: art('fridge_$i'),
                      builder: (context, child) => Transform.translate(
                        offset: Offset(0, s * _sway(i)),
                        child: child,
                      ),
                    ),
                  ),
                ),
              ),
            for (final (i, member) in sofa.indexed)
              at(
                Rect.fromCenter(
                  center: Offset(215 + (i - (sofa.length - 1) / 2) * 21, 318),
                  width: 26,
                  height: 26,
                ),
                IgnorePointer(
                  key: ValueKey<String>('house-seat-$i'),
                  child: ExcludeSemantics(
                    child: RosterAvatar(member: member, size: 26 * s),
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
              at(
                onPath(const Rect.fromLTWH(208, 536, 184, 108)),
                _needBubble(call, needy, needRect, s),
              )
            else if (_visit == null)
              at(
                onPath(const Rect.fromLTWH(234, 562, 154, 62)),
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
            _zado(s, goal == null ? onPath(_zadoHome) : _zadoIn(goal)),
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
    // One line each; a long one shrinks instead of spilling off the plate.
    Widget line(String text, double height, TextStyle style) => SizedBox(
      height: height * s,
      width: double.infinity,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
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
          borderRadius: BorderRadius.circular(garden ? 20 * s : 3 * s),
          onTap: () => _enter(room, r),
          child: Align(
            // The garden's plate lies on the grass under the tree.
            alignment: garden ? Alignment.bottomCenter : Alignment.topCenter,
            child: Container(
              key: ValueKey<String>('house-plate-${room.id}'),
              height: 33 * s,
              margin: EdgeInsets.all(3.5 * s),
              padding: EdgeInsets.symmetric(horizontal: 6 * s),
              decoration: BoxDecoration(
                color: const Color(0xE6FFFFFF),
                borderRadius: BorderRadius.circular(9 * s),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  line(
                    room.name,
                    16,
                    ZadType.labelLarge.copyWith(
                      fontSize: 13 * s,
                      height: 1.2,
                      fontWeight: FontWeight.w900,
                      color: const Color(0xFF2A2117),
                    ),
                  ),
                  line(
                    room.status,
                    14,
                    ZadType.labelSmall.copyWith(
                      fontSize: 11.5 * s,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF54493B),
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
      key: ZadTourKeys.scene,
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
    widget.onAsk,
    <Widget>[_says(widget.askLabel, s)],
  );

  Widget _needBubble(HouseCall call, HouseRoom? room, Rect? r, double s) {
    void open() => room == null ? call.open?.call() : _enter(room, r!);
    return Semantics(
      button: true,
      label: call.line,
      onTap: open,
      excludeSemantics: true,
      child: _bubble(s, const ValueKey<String>('house-need'), open, <Widget>[
        _says(call.line, s),
        SizedBox(height: 7 * s),
        Container(
          height: 42 * s,
          width: double.infinity,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xFFC64F1E),
            borderRadius: BorderRadius.circular(21 * s),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[_says(widget.goLabel, s, color: Colors.white)],
          ),
        ),
      ]),
    );
  }

  Widget _says(
    String text,
    double s, {
    Color color = const Color(0xFF23201A),
  }) => Flexible(
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        text,
        style: ZadType.labelLarge.copyWith(
          fontSize: 14 * s,
          height: 1.35,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    ),
  );

  Widget _bubble(
    double s,
    Key key,
    VoidCallback? onTap,
    List<Widget> children,
  ) => Material(
    color: Colors.white,
    elevation: 4,
    borderRadius: BorderRadius.circular(22 * s),
    child: InkWell(
      key: key,
      borderRadius: BorderRadius.circular(22 * s),
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 12 * s, vertical: 8 * s),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: children,
        ),
      ),
    ),
  );
}

/// Everything behind the house: the sky of the hour.
class _SkyPainter extends CustomPainter {
  new(this.sky, this.drift) : super(repaint: drift);

  final HouseSky sky;

  /// The house's idle loop, 0..1.
  final Animation<double> drift;

  @override
  bool shouldRepaint(_SkyPainter old) => old.sky != sky;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / kHouseDesign.width);
    void circle(double x, double y, double r, int argb) =>
        canvas.drawCircle(Offset(x, y), r, Paint()..color = Color(argb));
    void halo(Offset c, double r) => canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = const RadialGradient(
          colors: <Color>[Color(0xBFFFF2C2), Color(0x00FFF2C2)],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    void cloud(double x, double y, double k) {
      canvas
        ..save()
        ..translate(x, y)
        ..scale(k)
        ..drawPath(
          Path()
            ..addOval(const Rect.fromLTWH(0, 7, 60, 22))
            ..addOval(const Rect.fromLTWH(10, -2, 24, 24))
            ..addOval(const Rect.fromLTWH(24, -7, 30, 30)),
          Paint()..color = const Color(0xEBFFFFFF),
        )
        ..restore();
    }

    final all = Offset.zero & kHouseDesign;
    canvas.drawRect(
      all,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            sky.zenith,
            switch (sky) {
              HouseSky.day => const Color(0xFFDDF3F8),
              HouseSky.sunset => const Color(0xFFFFAE70),
              HouseSky.night => const Color(0xFF42588F),
            },
          ],
        ).createShader(all),
    );
    if (sky == HouseSky.night) {
      for (final (x, y, r) in const <(double, double, double)>[
        (30, 96, 1),
        (66, 140, 1.5),
        (108, 92, 2),
        (150, 120, 1),
        (252, 84, 1.5),
        (300, 130, 2),
        (346, 100, 1),
        (372, 160, 1.5),
        (24, 190, 2),
        (214, 72, 1),
        (330, 58, 1.5),
        (88, 48, 2),
      ]) {
        circle(x, y, r, 0xCCFFFFFF);
      }
      halo(const Offset(78, 112), 46);
      // The crescent.
      canvas.drawPath(
        Path()
          ..moveTo(84, 95)
          ..arcToPoint(
            const Offset(93, 121),
            radius: const Radius.circular(17),
            largeArc: true,
            clockwise: false,
          )
          ..arcToPoint(const Offset(84, 95), radius: const Radius.circular(14))
          ..close(),
        Paint()..color = const Color(0xFFFFF3C8),
      );
    } else {
      final sun = sky == HouseSky.day
          ? const Offset(214, 98)
          : const Offset(44, 236);
      halo(sun, 52);
      circle(sun.dx, sun.dy, 19, 0xFFFFD765);
      cloud(46 + worldBob(drift.value, amplitude: 9), 92, .9);
      cloud(296 - worldBob(drift.value, amplitude: 6), 150, .62);
    }
  }
}

/// How dark the hour is, 0 (day) to 1 (night).
double _dark(HouseSky sky) => switch (sky) {
  HouseSky.day => 0,
  HouseSky.sunset => .42,
  HouseSky.night => 1,
};

/// The outline of `hills.svg`, down to the bottom edge.
Path _hillsPath() => Path()
  ..moveTo(0, 392)
  ..quadraticBezierTo(70, 300, 160, 350)
  ..quadraticBezierTo(250, 400, 320, 322)
  ..quadraticBezierTo(390, 244, 400, 306)
  ..lineTo(400, 652)
  ..lineTo(0, 652)
  ..close();

/// The winter weeks: the hills under snow, a little grass still showing.
class _WinterGroundPainter extends CustomPainter {
  const new();

  @override
  bool shouldRepaint(_WinterGroundPainter old) => false;

  @override
  void paint(Canvas canvas, Size size) => canvas
    ..scale(size.width / kHouseDesign.width)
    ..drawPath(_hillsPath(), Paint()..color = const Color(0xD9F4F9FF));
}

/// Snow resting on the roof and the chimney, and a string of warm lights under
/// the eaves. Neutral: snow and lights only, as in `PinesDecor`.
class _WinterRoofPainter extends CustomPainter {
  const new();

  @override
  bool shouldRepaint(_WinterRoofPainter old) => false;

  static const List<Color> _bulbs = <Color>[
    Color(0xFFFFC94D),
    Color(0xFFF0634F),
    Color(0xFF4FC3A1),
    Color(0xFF6FB7F2),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / kHouseDesign.width);
    final snow = Paint()..color = const Color(0xFFF7FBFF);
    const peak = Offset(200, 110);
    for (final eave in const <Offset>[Offset(6, 238), Offset(394, 238)]) {
      canvas.drawLine(
        peak,
        eave,
        Paint()
          ..color = snow.color
          ..strokeWidth = 11
          ..strokeCap = StrokeCap.round,
      );
      // Uneven drifts, so it lies like snow and not like a painted line.
      for (var i = 1; i < 10; i++) {
        final at = Offset.lerp(peak, eave, i / 10)!;
        canvas.drawCircle(at + const Offset(0, 4), i.isEven ? 7 : 4.5, snow);
      }
    }
    canvas.drawRRect(
      RRect.fromLTRBR(285, 111, 329, 122, const Radius.circular(6)),
      snow,
    );
    for (var i = 0; i < 16; i++) {
      final at = Offset(26 + i * 23.2, i.isEven ? 243 : 246);
      final color = _bulbs[i % _bulbs.length];
      canvas
        ..drawCircle(at, 6, Paint()..color = color.withValues(alpha: .3))
        ..drawCircle(at, 3, Paint()..color = color);
    }
  }
}

/// Darkens the hills behind the house.
class _DuskPainter extends CustomPainter {
  new(this.sky);

  final HouseSky sky;

  @override
  bool shouldRepaint(_DuskPainter old) => old.sky != sky;

  @override
  void paint(Canvas canvas, Size size) {
    if (_dark(sky) == 0) return;
    canvas
      ..scale(size.width / kHouseDesign.width)
      ..drawPath(
        _hillsPath(),
        Paint()
          ..color = const Color(0xFF0A1840).withValues(alpha: .55 * _dark(sky)),
      );
  }
}

/// The evening inside: each room a shade darker under its own lamp, the
/// windows dark and the attic window lit.
class _LightsPainter extends CustomPainter {
  new(this.sky);

  final HouseSky sky;

  @override
  bool shouldRepaint(_LightsPainter old) => old.sky != sky;

  @override
  void paint(Canvas canvas, Size size) {
    final dark = _dark(sky);
    if (dark == 0) return;
    canvas.scale(size.width / kHouseDesign.width);
    Paint fill(int argb, double alpha) =>
        Paint()..color = Color(argb).withValues(alpha: alpha);
    for (final MapEntry(:key, value: r) in _rects.entries) {
      if (key == 'garden') continue;
      final lamp = Rect.fromCenter(
        center: Offset(r.center.dx, r.top + 20),
        width: r.width * 1.24,
        height: r.height * 1.9,
      );
      canvas
        ..save()
        ..clipRect(r)
        ..drawRect(r, fill(0xFF0B1546, .27 * dark))
        ..drawOval(
          lamp,
          Paint()
            ..shader = RadialGradient(
              colors: <Color>[
                const Color(0xFFFFC869).withValues(alpha: .48 * dark),
                const Color(0x00FF9A3D),
              ],
            ).createShader(lamp),
        )
        ..restore();
    }
    // The living-room and kitchen windows.
    for (final w in const <Rect>[
      Rect.fromLTWH(162, 280, 28, 24),
      Rect.fromLTWH(132, 402, 24, 20),
    ]) {
      canvas
        ..drawRect(w, fill(0xFF1B2C63, dark))
        ..drawRect(
          Rect.fromCenter(center: w.center, width: 2, height: w.height),
          fill(0xFFFFFFFF, 1),
        )
        ..drawRect(
          Rect.fromCenter(center: w.center, width: w.width, height: 2),
          fill(0xFFFFFFFF, 1),
        );
    }
    if (sky != HouseSky.night) return;
    canvas
      ..drawCircle(const Offset(200, 190), 44, fill(0xFFFFC869, .25))
      ..drawCircle(const Offset(200, 190), 26, fill(0xFFFFD873, 1))
      ..drawPath(
        Path()
          ..moveTo(203, 173)
          ..lineTo(190, 192)
          ..lineTo(199, 192)
          ..lineTo(196, 207)
          ..lineTo(210, 187)
          ..lineTo(201, 187)
          ..close(),
        fill(0xFFF5A81C, 1),
      );
  }
}
