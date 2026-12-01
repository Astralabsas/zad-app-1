/// بستان التسبيح on Home, as a world card: the garden's own scene (the tasbih
/// world's banner) with Zado beside the tree, the real count towards the next
/// stage with «سبحان الله» under it, and the family challenge ring when one
/// is running. Before today's first tasbih Zado nudges with one line. Before
/// the member has a tree there is no count to show, so the card invites the
/// first tasbih instead of printing «0 / 0».
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lottie/lottie.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_pressable.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/tasbiha/presentation/tasbiha_garden_scene.dart';
import 'package:zad/features/tasbiha/presentation/tasbiha_my_garden.dart';
import 'package:zad/features/tasbiha/presentation/tasbiha_screen.dart'
    show tasbihaIsNight;
import 'package:zad/shared/companion/application/fourth_wall.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/orb/domain/orb_occasion.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';
import 'package:zad/shared/tasbiha/application/tasbiha_controller.dart';
import 'package:zad/shared/tasbiha/domain/tasbiha.dart';
import 'package:zad/shared/worlds/world_card.dart';
import 'package:zad/shared/worlds/world_scene.dart';
import 'package:zad/shared/worlds/zad_world.dart';

// ZadSprings.Celebrate (0.4 / 500) out, ZadSprings.Press (0.55 / 600) back.
const SpringDescription _celebrate = SpringDescription(
  mass: 1,
  stiffness: 500,
  damping: 2 * 0.4 * 22.360679774998,
);
const SpringDescription _press = SpringDescription(
  mass: 1,
  stiffness: 600,
  damping: 2 * 0.55 * 24.494897427832,
);

/// The widget, with Kotlin's `AppearOnEntry` gap below it.
class TasbihaHomeSlot extends ConsumerStatefulWidget {
  /// Creates the slot.
  const new({super.key});

  @override
  ConsumerState<TasbihaHomeSlot> createState() => _TasbihaHomeSlotState();
}

class _TasbihaHomeSlotState extends ConsumerState<TasbihaHomeSlot> {
  @override
  void initState() {
    super.initState();
    // Kotlin's FamilyViewModel reads the tree when home opens.
    unawaited(
      Future<void>.microtask(() {
        if (!mounted) return;
        if (ref.read(tasbihaControllerProvider).myTrees.isEmpty) {
          unawaited(ref.read(tasbihaControllerProvider.notifier).load());
        }
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(tasbihaControllerProvider);
    final challenge = view.challenges.firstOrNull;
    final zone = ref.watch(accountTimeZoneProvider);
    final now = ref.read(nowProvider)();
    final tree = view.myTrees.firstOrNull;
    return Padding(
      padding: const EdgeInsets.only(bottom: ZadSpacing.lg),
      child: TasbihaHomeWidget(
        tree: tree,
        night: tasbihaIsNight(now, zone),
        startedToday: _startedToday(tree, now, zone),
        // Zado's line is his: off in kids mode and when the customer
        // switched the fourth wall off.
        mayNudge:
            ref.watch(fourthWallEnabledProvider) &&
            !ref.watch(kidsModeActiveProvider),
        onTasbih: () => ref.read(tasbihaControllerProvider.notifier).tap(),
        onOpen: () => unawaited(ZadScreens.showTasbihaScreen(context)),
        activeChallenge: challenge,
        challengeClicks: challenge == null
            ? 0
            : view.progress[challenge.id] ?? 0,
      ),
    );
  }
}

/// Whether the tree's last tasbih was today, by the account's own clock.
bool _startedToday(GardenTree? tree, DateTime now, String zone) {
  final last = tree?.lastTasbihAt;
  if (last == null) return false;
  final at = DateTime.tryParse(last);
  if (at == null) return false;
  try {
    final loc = tz.getLocation(zone);
    final a = tz.TZDateTime.from(at.toUtc(), loc);
    final b = tz.TZDateTime.from(now.toUtc(), loc);
    return a.year == b.year && a.month == b.month && a.day == b.day;
  } on Object {
    return at.toLocal().day == now.day && at.difference(now).inHours.abs() < 24;
  }
}

/// The card.
class TasbihaHomeWidget extends StatefulWidget {
  /// Creates the card.
  const new({
    required this.tree,
    required this.onTasbih,
    required this.onOpen,
    this.night = false,
    this.startedToday = true,
    this.mayNudge = false,
    this.activeChallenge,
    this.challengeClicks = 0,
    super.key,
  });

  /// The member's tree, or null before there is one.
  final GardenTree? tree;

  /// «سبحان الله».
  final VoidCallback onTasbih;

  /// Opens the garden.
  final VoidCallback onOpen;

  /// Night sky in the scene.
  final bool night;

  /// Whether today's first tasbih is already said.
  final bool startedToday;

  /// Whether Zado may speak (kids mode and the setting say no).
  final bool mayNudge;

  /// The family challenge, when one is running.
  final TasbihaChallenge? activeChallenge;

  /// The family's clicks on it.
  final int challengeClicks;

  @override
  State<TasbihaHomeWidget> createState() => _TasbihaHomeWidgetState();
}

class _TasbihaHomeWidgetState extends State<TasbihaHomeWidget>
    with TickerProviderStateMixin {
  late final AnimationController _tapScale = AnimationController.unbounded(
    vsync: this,
    value: 1,
  );
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 6400),
  );
  static const Animation<double> _rest = AlwaysStoppedAnimation<double>(1);
  bool _confetti = false;
  late int _lastLevel = widget.tree?.level ?? 1;

  @override
  void didUpdateWidget(TasbihaHomeWidget old) {
    super.didUpdateWidget(old);
    final level = widget.tree?.level ?? 1;
    if (level > _lastLevel) {
      setState(() => _confetti = true);
      Future<void>.delayed(const Duration(milliseconds: 2200), () {
        if (mounted) setState(() => _confetti = false);
      });
    }
    _lastLevel = level;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Reduced motion: the scene stands on its still frame.
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _loop
        ..stop()
        ..value = 0.25;
    } else if (!_loop.isAnimating) {
      _loop.repeat();
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    _tapScale.dispose();
    super.dispose();
  }

  Future<void> _tap() async {
    unawaited(HapticFeedback.selectionClick());
    widget.onTasbih();
    if (MediaQuery.disableAnimationsOf(context)) return;
    await _tapScale.animateWith(
      SpringSimulation(_celebrate, _tapScale.value, 1.22, 0),
    );
    if (!mounted) return;
    await _tapScale.animateWith(
      SpringSimulation(_press, _tapScale.value, 1, 0),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final tree = widget.tree;

    final next = tree?.nextLevelAt();
    final mature = tree != null && (next == null || next == 1 << 31);

    final line = tree == null
        ? l10n.tasbihaHomeStart
        : mature
        ? l10n.tasbihaHomeMature(tree.score)
        : '${tree.score} / $next';

    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final nudge = widget.mayNudge && !widget.startedToday;

    return ZadWorldCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _GardenBanner(
            loop: _loop,
            rest: _rest,
            level: tree?.level ?? 1,
            flowers: flowersOf(tree?.score ?? 0),
            night: widget.night,
            still: still,
            nudge: nudge ? l10n.tasbihaHomeNudge : null,
            label: l10n.tasbihaGarden,
            onTap: widget.onOpen,
          ),
          const SizedBox(height: ZadSpacing.md),
          Stack(
            alignment: Alignment.center,
            children: <Widget>[
              _CountRow(
                title: l10n.tasbihaGarden,
                line: line,
                progress: tree?.progressToNext(),
                onOpen: widget.onOpen,
                button: tree == null
                    ? null
                    : ScaleTransition(
                        scale: _tapScale,
                        child: _TasbihButton(onPressed: _tap),
                      ),
              ),
              if (_confetti)
                IgnorePointer(
                  child: Lottie.asset(
                    'assets/lottie/lottie_confetti_burst.json',
                    width: 140,
                    height: 140,
                    repeat: false,
                  ),
                ),
            ],
          ),
          if (widget.activeChallenge case final c?) ...<Widget>[
            const SizedBox(height: ZadSpacing.md),
            _ChallengeRow(challenge: c, clicks: widget.challengeClicks),
          ],
        ],
      ),
    );
  }
}

/// The garden's banner: the tasbih world's own scene with Zado by the tree,
/// and his nudge when today's tasbih has not started. A tap opens the garden.
class _GardenBanner extends StatelessWidget {
  const new({
    required this.loop,
    required this.rest,
    required this.level,
    required this.flowers,
    required this.night,
    required this.still,
    required this.nudge,
    required this.label,
    required this.onTap,
  });

  final Animation<double> loop;
  final Animation<double> rest;
  final int level;
  final int flowers;
  final bool night;
  final bool still;
  final String? nudge;
  final String label;
  final VoidCallback onTap;

  static const double _height = 168;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(ZadRadii.chip),
        child: SizedBox(
          height: _height,
          child: LayoutBuilder(
            builder: (context, box) {
              final s = box.maxWidth / kWorldSceneSize.width;
              return Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  Positioned.fill(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: _BottomAligned(
                          TasbihaGardenScene(
                            loop,
                            level: level,
                            flowers: flowers,
                            night: night,
                            bloom: rest,
                            pulse: rest,
                          ),
                          s,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 120 * s,
                    bottom: 6,
                    child: ExcludeSemantics(
                      child: CompanionOrb(
                        state: night
                            ? CompanionState.sleepy
                            : CompanionState.happy,
                        occasion: OrbOccasion.none,
                        size: 84,
                        animated: !still,
                      ),
                    ),
                  ),
                  if (nudge case final line?)
                    PositionedDirectional(
                      start: ZadSpacing.sm,
                      top: ZadSpacing.sm,
                      width: box.maxWidth * 0.62,
                      child: DecoratedBox(
                        key: const ValueKey<String>('tasbiha-home-nudge'),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(ZadRadii.chip),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: ZadSpacing.md,
                            vertical: ZadSpacing.sm,
                          ),
                          child: Text(
                            line,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: ZadType.labelMedium.copyWith(
                              color: ZadColors.ink,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}

/// Paints the 430x230 garden scaled to the width and standing on the bottom
/// edge, so a short banner shows the ground, the flowers and the tree.
class _BottomAligned extends CustomPainter {
  new(this.inner, this.scale) : super(repaint: inner);

  final CustomPainter inner;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..translate(0, size.height - kWorldSceneSize.height * scale)
      ..scale(scale);
    inner.paint(canvas, kWorldSceneSize);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BottomAligned old) =>
      old.scale != scale || inner.shouldRepaint(old.inner);
}

/// Title, the count line and its bar, with the tasbih button at the end.
class _CountRow extends StatelessWidget {
  const new({
    required this.title,
    required this.line,
    required this.onOpen,
    this.progress,
    this.button,
  });

  final String title;
  final String line;
  final double? progress;
  final VoidCallback onOpen;
  final Widget? button;

  @override
  Widget build(BuildContext context) {
    final color = ZadWorld.tas.color;
    return Row(
      children: <Widget>[
        Expanded(
          child: InkWell(
            onTap: onOpen,
            borderRadius: BorderRadius.circular(ZadRadii.chip),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(title, style: ZadType.titleSmall),
                  Text(
                    line,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: ZadType.labelSmall.copyWith(
                      color: color,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (progress case final p?) ...<Widget>[
                    const SizedBox(height: ZadSpacing.xs),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(ZadRadii.pill),
                      child: LinearProgressIndicator(
                        value: p.clamp(0, 1),
                        minHeight: 6,
                        color: color,
                        backgroundColor: color.withValues(alpha: 0.14),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        if (button case final b?) ...<Widget>[
          const SizedBox(width: ZadSpacing.md),
          b,
        ],
      ],
    );
  }
}

/// «سبحان الله»: the dhikr itself, so it stays Arabic in every locale.
class _TasbihButton extends StatelessWidget {
  const new({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => ZadPressable(
    scale: 0.96,
    onPressed: onPressed,
    child: Container(
      constraints: const BoxConstraints(minHeight: 44),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.md),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(ZadRadii.chip),
        color: ZadWorld.tas.color,
      ),
      child: Text(
        'سبحان الله', // l10n: data
        style: ZadType.labelLarge.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
  );
}

/// The family challenge: a real progress ring, hidden when none runs — no
/// fake empty state.
class _ChallengeRow extends StatelessWidget {
  const new({required this.challenge, required this.clicks});

  final TasbihaChallenge challenge;
  final int clicks;

  @override
  Widget build(BuildContext context) {
    final target = challenge.targetClicks < 1 ? 1 : challenge.targetClicks;
    final progress = (clicks / target).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: ZadSpacing.md,
        vertical: ZadSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: ZadWorld.tas.color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(ZadRadii.chip),
      ),
      child: Row(
        children: <Widget>[
          SizedBox.square(
            dimension: 40,
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                SizedBox.square(
                  dimension: 40,
                  child: CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 4,
                    color: ZadWorld.tas.color,
                    backgroundColor: ZadWorld.tas.color.withValues(alpha: 0.15),
                  ),
                ),
                Text(
                  '${(progress * 100).toInt()}%',
                  style: ZadType.labelSmall.copyWith(
                    color: ZadWorld.tas.color,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: ZadSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  challenge.title,
                  maxLines: 1,
                  style: ZadType.titleSmall.copyWith(
                    color: ZadColors.ink,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  context.l10n.tasbihaProgress(clicks, challenge.targetClicks),
                  style: ZadType.labelMedium.copyWith(
                    color: ZadColors.inkMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
