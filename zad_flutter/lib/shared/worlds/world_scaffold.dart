/// ONE identity for every page of the app (owner, 15/11).
///
/// `ZadWorldScaffold` is the only place that decides a world's header layout,
/// the eyebrow / title / state-line type, the card style (`ZadWorldCard`),
/// spacing, the back button, the «متصلة بـ» strip, the backdrop and how the
/// companion stands in the scene. A world may vary ONLY: its [ZadWorld]
/// (colour), its scene painter, the companion's pose and position
/// ([ZadWorldZado]), and its body slivers. There are deliberately no
/// parameters for fonts, paddings or header layout — if a page needs one,
/// change it here, for all pages. The backdrop rule (a tenth of the world
/// colour over white, down to the canvas) lives in `ZadWorldColors.tint`.
///
/// In a scene he is alive: he glances about, hops and waves by himself, his
/// eyes go to a touch on the scene, and a tap on him makes him jump. Reduced
/// motion and `ZadIdleMotion.loops` off hold all of it still.
///
/// The companion is the customer's own (`companionLookProvider`: persona,
/// stage, outfit); Zado's default look only when none is saved yet. On an
/// occasion he dresses for it (the orb reads `orbOccasionProvider`) and the
/// scene takes its atmosphere (`ZadSlots.worldSeasonLayer`).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/components/zad_idle_motion.dart';
import 'package:zad/core/design/components/zad_scene.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/companion/application/companion_controller.dart';
import 'package:zad/shared/companion/domain/companion_catalog.dart';
import 'package:zad/shared/navigation/zad_slots.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';
import 'package:zad/shared/worlds/world_links.dart';
import 'package:zad/shared/worlds/world_scene.dart';
import 'package:zad/shared/worlds/world_tone.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// How much of the width the scene takes on a small phone.
const double kCompactSceneScale = 0.78;

/// Paints a scene in the 430×230 design space; repaints from [loop].
typedef ZadSceneBuilder = CustomPainter Function(Animation<double> loop);

/// Where the companion stands in the scene, in design-space units, and how
/// it feels.
@immutable
class ZadWorldZado {
  /// Creates a placement.
  const new({
    this.left = 40,
    this.top = 40,
    this.size = 150,
    this.state = CompanionState.happy,
  });

  /// Distance from the scene's left edge.
  final double left;

  /// Distance from the scene's top.
  final double top;

  /// The box it is drawn in.
  final double size;

  /// Its mood — the pose.
  final CompanionState state;
}

/// A page's add (or scan) button, for [ZadWorldScaffold.headerAction]: at the
/// top, covering nothing. Only the companion floats (owner, 2026-12-04).
class ZadHeaderAction extends StatelessWidget {
  /// [secondary] is the quieter look, for a second button beside the add.
  const new({
    required this.tooltip,
    required this.onPressed,
    this.icon = const Icon(Icons.add),
    this.secondary = false,
    super.key,
  });

  /// What it does, for a long press and a screen reader.
  final String tooltip;

  /// The tap.
  final VoidCallback? onPressed;

  /// Defaults to a plus.
  final Widget icon;

  /// Light instead of filled.
  final bool secondary;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return IconButton.filled(
      onPressed: onPressed,
      tooltip: tooltip,
      icon: icon,
      style: IconButton.styleFrom(
        minimumSize: const Size(48, 48),
        backgroundColor: secondary ? scheme.surface : scheme.primary,
        foregroundColor: secondary ? scheme.primary : scheme.onPrimary,
      ),
    );
  }
}

/// Under this, a world page is plain: no scene, no title, no links strip.
/// Only its state line and its add button remain, and [footer] ends the
/// scroll. The household tab uses it to put four worlds under one title.
class ZadPlainWorlds extends InheritedWidget {
  /// Creates the scope; [footer] is the list that closes each page.
  const new({required super.child, this.footer, super.key});

  /// What ends the scroll in place of the links strip.
  final Widget? footer;

  /// The scope above [context], or null for a page that draws itself fully.
  static ZadPlainWorlds? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ZadPlainWorlds>();

  @override
  bool updateShouldNotify(ZadPlainWorlds old) => footer != old.footer;
}

/// One world's page.
class ZadWorldScaffold extends ConsumerStatefulWidget {
  /// Creates a world page. [slivers] are the body, under the scene; the
  /// links strip follows them. [showBack] defaults to "this route can pop".
  /// [overlay] floats above the scroll (a button), [onRefresh] adds
  /// pull-to-refresh, [bottomInset] keeps the last card clear of a floating
  /// button.
  const new({
    required this.world,
    required this.title,
    required this.slivers,
    this.scene,
    this.stage,
    this.eyebrow,
    this.stateLine,
    this.zado = const ZadWorldZado(),
    this.showBack,
    this.overlay,
    this.headerEndInset = 0,
    this.headerAction,
    this.onRefresh,
    this.bottomInset = ZadSpacing.xl,
    this.dockHeight = 0,
    this.bottomBar,
    this.showLinks = true,
    this.tone = ZadWorldTone.light,
    this.scrollKey,
    this.onZadoTap,
    this.zadoLine,
    this.momentLine,
    super.key,
  }) : assert(
         (scene == null) != (stage == null),
         'a world has a scene or a stage, not both and not neither',
       );

  /// Which world — its colour and its links.
  final ZadWorld world;

  /// The heavy title.
  final String title;

  /// Small line above the title, in the world colour.
  final String? eyebrow;

  /// The one state line under the title, in the world colour.
  final String? stateLine;

  /// The scene (with the companion in it).
  final ZadSceneBuilder? scene;

  /// Instead of a scene: a widget that is the world's whole first screen
  /// under the title (the brain's interactive map, which holds the companion
  /// itself).
  final Widget? stage;

  /// The companion's pose and position.
  final ZadWorldZado zado;

  /// The body.
  final List<Widget> slivers;

  /// A tap on the companion in the scene (Home: opens the voice). When set,
  /// the scene also enters through `ZadScene` and the companion reacts (a
  /// wave, a blink) and may say one throttled line.
  final VoidCallback? onZadoTap;

  /// Asked on each tap of the companion: the line he says, or null (the
  /// engine's gap, cap, kids mode and the off switch decide).
  final String? Function()? zadoLine;

  /// Asked once when the scene first shows: a line under the scene, or null.
  final String? Function()? momentLine;

  /// Show the back button; null shows it when the route can pop.
  final bool? showBack;

  /// Floats over the scroll.
  final Widget? overlay;

  /// Extra room kept free at the end of the title block, for an [overlay]
  /// button that floats over it. The title wraps before it.
  final double headerEndInset;

  /// A button at the end of the title block. It is part of the page, so it
  /// scrolls with it and covers nothing.
  final Widget? headerAction;

  /// Pull-to-refresh.
  final Future<void> Function()? onRefresh;

  /// Space after the links strip.
  final double bottomInset;

  /// Light (default) or the dark night variant.
  final ZadWorldTone tone;

  /// Keeps the scroll offset when the shell rebuilds the page (a tab).
  final Key? scrollKey;

  /// A strip at the bottom the scroll never enters: for an [overlay] that is
  /// a full-width bar (a pay or add bar).
  final double dockHeight;

  /// A bar pinned under the scroll, inside the safe area. It rises with the
  /// keyboard (a composer, a continue button). Null keeps today's layout.
  final Widget? bottomBar;

  /// Show the forced links strip at the end of the scroll. Default true; a
  /// screen with a [bottomBar] may hide it.
  final bool showLinks;

  @override
  ConsumerState<ZadWorldScaffold> createState() => _ZadWorldScaffoldState();
}

class _ZadWorldScaffoldState extends ConsumerState<ZadWorldScaffold>
    with SingleTickerProviderStateMixin {
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 6400),
  );
  Timer? _reactTimer;
  Timer? _lineTimer;
  Timer? _lookBack;
  Offset _gaze = Offset.zero;
  bool _waving = false;
  int _blink = 0;
  String? _said;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still =
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false) ||
        !ZadIdleMotion.loops;
    if (still) {
      _gaze = Offset.zero;
      _loop
        ..stop()
        ..value = 0.25;
    } else if (!_loop.isAnimating) {
      _loop.repeat();
    }
  }

  @override
  void dispose() {
    _reactTimer?.cancel();
    _lineTimer?.cancel();
    _lookBack?.cancel();
    _loop.dispose();
    super.dispose();
  }

  /// His eyes go to a touch on the scene, then back. [to] is from his middle,
  /// in design-space units.
  void _lookAt(Offset to) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return;
    setState(() {
      _gaze = Offset(
        (to.dx / 90).clamp(-1.0, 1.0),
        (to.dy / 90).clamp(-1.0, 1.0),
      );
    });
    _lookBack?.cancel();
    _lookBack = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _gaze = Offset.zero);
    });
  }

  void _tapZado() {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final line = widget.zadoLine?.call();
    setState(() {
      if (!still) {
        _waving = true;
        _blink++;
      }
      _said = line;
    });
    _reactTimer?.cancel();
    _reactTimer = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _waving = false);
    });
    _lineTimer?.cancel();
    if (line != null) {
      _lineTimer = Timer(const Duration(milliseconds: 3600), () {
        if (mounted) setState(() => _said = null);
      });
    }
    widget.onZadoTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.world;
    final back = widget.showBack ?? (ModalRoute.of(context)?.canPop ?? false);
    final look = ref.watch(companionLookProvider) ?? const CompanionLook();
    final plain = ZadPlainWorlds.maybeOf(context);
    Widget scroll = CustomScrollView(
      key: widget.scrollKey,
      slivers: <Widget>[
        SliverToBoxAdapter(
          child: plain == null
              ? _header(context, back, look)
              : _plainHeader(context),
        ),
        ...widget.slivers,
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            ZadSpacing.gutter,
            ZadSpacing.lg,
            ZadSpacing.gutter,
            widget.bottomInset,
          ),
          sliver: SliverToBoxAdapter(
            child: plain != null
                ? (plain.footer ?? const SizedBox.shrink())
                : widget.showLinks
                ? ZadWorldLinks(world: w)
                : const SizedBox.shrink(),
          ),
        ),
      ],
    );
    if (widget.onRefresh != null) {
      scroll = RefreshIndicator(onRefresh: widget.onRefresh!, child: scroll);
    }
    final bar = widget.bottomBar;
    final body = SafeArea(top: back, bottom: false, child: scroll);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: widget.tone.isDark
              ? const <Color>[ZadWorldColors.darkTop, ZadWorldColors.darkBottom]
              : <Color>[ZadWorldColors.tint(w.color), ZadColors.canvasMid],
        ),
      ),
      child: ZadWorldToneScope(
        tone: widget.tone,
        child: Stack(
          children: <Widget>[
            // A pushed page has no app bar above it: without this its back
            // arrow and title drew under the clock and battery (emulator,
            // 2026-12-03). A tab sits under the shell header already.
            Positioned.fill(
              bottom: widget.dockHeight,
              child: bar == null
                  ? body
                  : Column(
                      children: <Widget>[
                        Expanded(child: body),
                        Padding(
                          padding: EdgeInsets.only(
                            bottom: MediaQuery.viewInsetsOf(context).bottom,
                          ),
                          child: SafeArea(top: false, child: bar),
                        ),
                      ],
                    ),
            ),
            ?widget.overlay,
          ],
        ),
      ),
    );
  }

  /// The plain page's top: one calm line and the add button.
  Widget _plainHeader(BuildContext context) {
    final line = widget.stateLine ?? widget.eyebrow;
    if (line == null && widget.headerAction == null) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ZadSpacing.gutter,
        ZadSpacing.xs,
        ZadSpacing.gutter,
        0,
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              line ?? '',
              style: ZadType.labelLarge.copyWith(color: ZadColors.inkMuted),
            ),
          ),
          ?widget.headerAction,
        ],
      ),
    );
  }

  Widget _header(BuildContext context, bool back, CompanionLook look) {
    final l = context.l10n;
    final w = widget.world;
    // The heavy Arabic title paints taller than its 39dp line box (its
    // ascenders overshoot upward), and the overshoot grows with the user's
    // text scale while a fixed gap does not: at 1.3 the top of the greeting
    // was cut (owner's phone, 2026-12-02). The gap grows with the scale.
    final overshoot =
        MediaQuery.textScalerOf(context).scale(ZadType.worldTitle.fontSize!) -
        ZadType.worldTitle.fontSize!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: EdgeInsetsDirectional.fromSTEB(
            ZadSpacing.gutter,
            ZadSpacing.lg + overshoot * 0.3,
            ZadSpacing.gutter + widget.headerEndInset,
            0,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    if (back)
                      IconButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        tooltip: l.worldBack,
                        icon: const Icon(Icons.arrow_back_ios_new_rounded),
                        style: IconButton.styleFrom(
                          minimumSize: const Size(44, 44),
                          foregroundColor: widget.tone.ink,
                        ),
                      ),
                    if (widget.eyebrow != null)
                      Text(
                        widget.eyebrow!,
                        style: ZadType.labelMedium.copyWith(
                          color: widget.tone.accent(w.color),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    Text(
                      widget.title,
                      style: ZadType.worldTitle.copyWith(
                        color: widget.tone.ink,
                      ),
                    ),
                    if (widget.stateLine != null) ...<Widget>[
                      const SizedBox(height: ZadSpacing.xs),
                      Text(
                        widget.stateLine!,
                        style: ZadType.titleMedium.copyWith(
                          color: widget.tone.accent(w.color),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              ?widget.headerAction,
            ],
          ),
        ),
        const SizedBox(height: ZadSpacing.sm),
        if (widget.stage != null)
          widget.stage!
        else if (widget.onZadoTap != null)
          ZadScene(
            momentLine: widget.momentLine,
            momentBuilder: (context, line) => Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: ZadSpacing.gutter,
              ),
              child: Text(
                line,
                textAlign: TextAlign.center,
                style: ZadType.labelMedium.copyWith(color: widget.tone.ink),
              ),
            ),
            child: _scene(look),
          )
        else
          _scene(look),
      ],
    );
  }

  Widget _scene(CompanionLook look) {
    final z = widget.zado;
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final screen = MediaQuery.sizeOf(context);
    // On a small phone (360×640) the full-width scene pushed the balance and
    // the first card off the first screen (customer-journey audit): it is
    // drawn smaller, centred, nothing cropped.
    final compact = screen.width <= 400 && screen.height < 720;
    return LayoutBuilder(
      builder: (context, c) {
        final sceneWidth = c.maxWidth * (compact ? kCompactSceneScale : 1);
        final s = sceneWidth / kWorldSceneSize.width;
        return Directionality(
          textDirection: TextDirection.ltr,
          child: ExcludeSemantics(
            child: Center(
              child: SizedBox(
                width: sceneWidth,
                height: kWorldSceneSize.height * s,
                // It only watches: the touch goes where it was going.
                child: Listener(
                  behavior: HitTestBehavior.translucent,
                  onPointerDown: (e) => _lookAt(
                    e.localPosition / s -
                        Offset(z.left + z.size / 2, z.top + z.size / 2),
                  ),
                  child: Stack(
                    // A companion that paints a hair past its box is not cut.
                    clipBehavior: Clip.none,
                    children: <Widget>[
                      Positioned.fill(
                        child: RepaintBoundary(
                          child: CustomPaint(
                            painter: ScaledScene(widget.scene!(_loop), s),
                          ),
                        ),
                      ),
                      // The occasion's air: over the painting, under the
                      // companion and his bubble, and never in a tap's way.
                      Positioned.fill(
                        child: IgnorePointer(
                          child: ZadSlots.worldSeasonLayer(
                            dark: widget.tone.isDark,
                          ),
                        ),
                      ),
                      Positioned(
                        left: z.left * s,
                        top: z.top * s,
                        child: CompanionOrb(
                          look: look,
                          state: _waving ? CompanionState.celebrating : z.state,
                          size: z.size * s,
                          animated: !still && ZadIdleMotion.loops,
                          lively: true,
                          gaze: _gaze,
                          blinkTrigger: _blink,
                          jumpTrigger: _blink,
                          onTap: widget.onZadoTap == null ? null : _tapZado,
                        ),
                      ),
                      if (_said != null)
                        Positioned(
                          left: (z.left + z.size * 0.7) * s,
                          top: (z.top - 6) * s,
                          width: 190 * s,
                          child: Directionality(
                            textDirection: Directionality.of(context),
                            child: DecoratedBox(
                              key: const ValueKey<String>('zado-line'),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(ZadSpacing.sm),
                                child: Text(
                                  _said!,
                                  style: ZadType.labelMedium.copyWith(
                                    color: ZadColors.ink,
                                  ),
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
          ),
        );
      },
    );
  }
}
