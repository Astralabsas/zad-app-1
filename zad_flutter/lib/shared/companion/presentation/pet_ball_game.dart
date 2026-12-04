/// «العب معاه»: a 20-second game with رفيق زاد (owner, 2026-10-13: «لعبة
/// بسيطة او نشاطات غير الاكل»). A ball pops up somewhere in the yard; each
/// catch is a point, and a missed ball moves on. The pet cheers every
/// catch, and the game ends with a pat — joy, the same as petting it.
///
/// Catches in a row build a combo (more points per catch) and every few
/// catches a level makes the ball wait less (`BallRun`). The round ends
/// through the games' shared loop (`GameRound`, `GameEndCard`): the server
/// grants the seeds (ZAD_COMPANION.md — only the server grants those).
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_motion.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/ads/application/play_hold.dart';
import 'package:zad/shared/companion/application/game_round.dart';
import 'package:zad/shared/companion/application/game_stats_controller.dart';
import 'package:zad/shared/companion/application/pet_care_controller.dart';
import 'package:zad/shared/companion/domain/ball_run.dart';
import 'package:zad/shared/companion/domain/game_stats.dart';
import 'package:zad/shared/companion/domain/zad_game.dart';
import 'package:zad/shared/companion/presentation/game_end_card.dart';
import 'package:zad/shared/companion/presentation/game_hud.dart';
import 'package:zad/shared/companion/presentation/game_loop.dart';
import 'package:zad/shared/companion/presentation/game_pause.dart';
import 'package:zad/shared/orb/application/pet_sound.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';

/// Opens the game; resolves to the score.
Future<int?> showPetBallGame(BuildContext context, {required String name}) =>
    Navigator.of(context).push<int>(
      MaterialPageRoute<int>(
        fullscreenDialog: true,
        builder: (_) => PetBallGame(name: name),
      ),
    );

/// The game's screen.
class PetBallGame extends ConsumerStatefulWidget {
  /// Creates it.
  const new({required this.name, this.rng, super.key});

  /// The pet's name.
  final String name;

  /// Where the balls fall; tests pass a seeded one.
  final math.Random? rng;

  /// How long a round lasts.
  static const int seconds = 20;

  @override
  ConsumerState<PetBallGame> createState() => _PetBallGameState();
}

class _PetBallGameState extends ConsumerState<PetBallGame> with AdFreePlay {
  late final math.Random _rng = widget.rng ?? math.Random();
  Timer? _clock;
  Timer? _next;
  int _left = PetBallGame.seconds;
  final BallRun _run = BallRun();
  late final GameRound _round = GameRound(ref.read, ZadGame.ball);
  bool _newBest = false;
  int _bestBefore = 0;
  int _ball = 0;
  Offset _at = const Offset(0.5, 0.4);
  CompanionState _mood = CompanionState.happy;
  bool _over = false;
  bool _paused = false;
  Timer? _moodTimer;
  late final AppLeaveWatcher _watcher;
  final ValueNotifier<int> _frame = ValueNotifier<int>(0);

  /// Balls only, one glyph each: Material's `sports_tennis` is a racket and
  /// read as «where is the ball?» under «اصطاد الكورة».
  static const List<IconData> _balls = <IconData>[
    Icons.sports_soccer,
    Icons.sports_basketball,
    Icons.sports_volleyball,
    Icons.sports_baseball,
  ];

  @override
  void initState() {
    super.initState();
    _watcher = AppLeaveWatcher(_pause);
    _bestBefore = ref.read(gameStatsProvider(ZadGame.ball.id)).best;
    _startClock();
    _drop();
  }

  void _startClock() {
    _clock?.cancel();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _left--);
      if (_left <= 0) _end();
    });
  }

  /// The app was left: stop both timers until «كمّل».
  void _pause() {
    if (_over || _paused) return;
    _clock?.cancel();
    _next?.cancel();
    setState(() => _paused = true);
  }

  void _resume() {
    setState(() => _paused = false);
    _startClock();
    _arm();
  }

  @override
  void dispose() {
    _clock?.cancel();
    _next?.cancel();
    _moodTimer?.cancel();
    _watcher.dispose();
    _frame.dispose();
    _round.dispose();
    super.dispose();
  }

  /// A new ball; it moves on by itself if not caught in time.
  void _drop() {
    _next?.cancel();
    setState(() {
      _ball++;
      _at = Offset(
        0.1 + _rng.nextDouble() * 0.8,
        0.05 + _rng.nextDouble() * 0.7,
      );
    });
    _arm();
  }

  /// Each level waits less, never under 0.7s; a ball not caught moves on.
  void _arm() {
    _next?.cancel();
    _next = Timer(Duration(milliseconds: _run.ballMillis), () {
      if (!mounted || _over) return;
      // It got away: the combo starts again, and the pet is let down a bit.
      unawaited(HapticFeedback.selectionClick());
      _run.miss();
      _flash(CompanionState.sad, 350);
      _drop();
    });
  }

  void _flash(CompanionState mood, int millis) {
    _moodTimer?.cancel();
    setState(() => _mood = mood);
    _moodTimer = Timer(Duration(milliseconds: millis), () {
      if (mounted && !_over) setState(() => _mood = CompanionState.happy);
    });
  }

  void _catch() {
    if (_over || _paused) return;
    unawaited(HapticFeedback.lightImpact());
    playPetSound(PetSound.cuteSqueak);
    _run.hit();
    _frame.value++;
    _flash(CompanionState.celebrating, 500);
    _drop();
  }

  void _end() {
    if (_over) return;
    _clock?.cancel();
    _next?.cancel();
    ref.read(petCareProvider.notifier).pet();
    playPetSound(PetSound.purr);
    _round.end(_run.score);
    unawaited(_round.claim());
    _newBest = ref.read(gameStatsProvider(ZadGame.ball.id)).best > _bestBefore;
    setState(() {
      _over = true;
      _mood = CompanionState.celebrating;
    });
  }

  String _verdict(ZadL10n l) => switch (_run.score) {
    0 => l.ballVerdict0(widget.name),
    < 8 => l.ballVerdict1(widget.name),
    < 15 => l.ballVerdict2(widget.name),
    _ => l.ballVerdict3(widget.name),
  };

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final stats = ref.watch(gameStatsProvider(ZadGame.ball.id));
    return _scaffold(context, l, stats);
  }

  Widget _scaffold(BuildContext context, ZadL10n l, GameStats stats) =>
      Scaffold(
        backgroundColor: ZadColors.surface,
        appBar: AppBar(
          title: Text(l.ballGameTitle(widget.name)),
          actions: <Widget>[
            Center(
              child: Padding(
                padding: const EdgeInsetsDirectional.only(end: ZadSpacing.lg),
                child: Semantics(
                  liveRegion: false,
                  child: Text(
                    l.ballGameClock(_left),
                    key: const ValueKey<String>('pet-game-clock'),
                    style: ZadType.titleMedium,
                  ),
                ),
              ),
            ),
          ],
        ),
        body: Stack(
          children: <Widget>[
            SafeArea(
              child: Column(
                children: <Widget>[
                  GameHud(
                    score: () => _run.score,
                    best: math.max(stats.best, _over ? 0 : _bestBefore),
                    frame: _frame,
                    scoreKey: const ValueKey<String>('pet-game-score'),
                    extra: () => Text(
                      _run.combo > 1
                          ? '${l.gameLevel(_run.level)} · '
                                '${l.gameCombo(_run.combo)}'
                          : l.gameLevel(_run.level),
                      key: const ValueKey<String>('pet-game-combo'),
                      style: ZadType.titleSmall,
                    ),
                  ),
                  Text(
                    _over ? _verdict(l) : l.ballGameHint,
                    textAlign: TextAlign.center,
                    style: ZadType.bodyMedium.copyWith(
                      color: ZadColors.textTertiary,
                    ),
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (_, c) => Stack(
                        children: <Widget>[
                          Align(
                            alignment: Alignment.bottomCenter,
                            child: Padding(
                              padding: const EdgeInsets.only(
                                bottom: ZadSpacing.lg,
                              ),
                              child: CompanionOrb(state: _mood, size: 120),
                            ),
                          ),
                          if (!_over)
                            AnimatedPositioned(
                              key: const ValueKey<String>('pet-game-ball'),
                              duration: ZadDuration.quick,
                              curve: ZadCurves.springy,
                              left: _at.dx * (c.maxWidth - 64),
                              top: _at.dy * (c.maxHeight - 200),
                              child: GestureDetector(
                                onTap: _catch,
                                child: TweenAnimationBuilder<double>(
                                  key: ValueKey<int>(_ball),
                                  tween: Tween<double>(begin: 0.3, end: 1),
                                  duration: ZadDuration.quick,
                                  curve: ZadCurves.springy,
                                  builder: (_, s, child) =>
                                      Transform.scale(scale: s, child: child),
                                  child: SizedBox.square(
                                    dimension: 64,
                                    child: Center(
                                      child: Icon(
                                        _balls[_ball % _balls.length],
                                        size: 48,
                                        color: ZadColors.mustardOchre,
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
                ],
              ),
            ),
            if (_paused)
              Positioned.fill(child: GamePauseOverlay(onResume: _resume)),
            if (_over)
              Positioned.fill(
                child: GameScrim(
                  child: GameEndCard(
                    round: _round,
                    stats: ref.watch(gameStatsProvider(ZadGame.ball.id)),
                    today: ref
                        .read(gameStatsProvider(ZadGame.ball.id).notifier)
                        .today(),
                    title: _verdict(l),
                    newBest: _newBest,
                    adsAllowed: ref.watch(adsAllowedProvider),
                    onAgain: () => Navigator.of(context).pushReplacement(
                      MaterialPageRoute<int>(
                        fullscreenDialog: true,
                        builder: (_) => PetBallGame(name: widget.name),
                      ),
                    ),
                    onLeave: () => Navigator.of(context).pop(_run.score),
                  ),
                ),
              ),
          ],
        ),
      );
}
