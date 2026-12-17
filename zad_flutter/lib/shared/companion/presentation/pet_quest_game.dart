/// «مغامرة زادو»: a side-scrolling platformer with رفيق زاد. The user's own
/// companion runs across platforms, gaps, spikes and walkers; a touch jumps
/// (hold for higher), the two edge buttons slow him down or speed him up, a
/// stomp from above beats an enemy, the flag opens a harder level, three
/// lives per run. The simulation is `QuestGame`; the scene is `QuestPainter`.
///
/// «كمّل من مكانك» is offered once per run after the last life, behind a
/// rewarded ad the customer taps; absent when ads are not allowed (kids mode,
/// paid plan). No ad ever shows during play. Seeds come from the server after
/// the run (`GameRound`); the coins picked up on the way are score only.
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
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/ads/application/play_hold.dart';
import 'package:zad/shared/ads/data/rewarded_ads.dart';
import 'package:zad/shared/auth/application/session_controller.dart';
import 'package:zad/shared/companion/application/companion_controller.dart';
import 'package:zad/shared/companion/application/game_round.dart';
import 'package:zad/shared/companion/application/game_stats_controller.dart';
import 'package:zad/shared/companion/application/pet_care_controller.dart';
import 'package:zad/shared/companion/domain/companion_catalog.dart';
import 'package:zad/shared/companion/domain/quest_game.dart';
import 'package:zad/shared/companion/domain/zad_game.dart';
import 'package:zad/shared/companion/presentation/game_art.dart';
import 'package:zad/shared/companion/presentation/game_end_card.dart';
import 'package:zad/shared/companion/presentation/game_hud.dart';
import 'package:zad/shared/companion/presentation/game_loop.dart';
import 'package:zad/shared/companion/presentation/game_pause.dart';
import 'package:zad/shared/companion/presentation/quest_painter.dart';
import 'package:zad/shared/orb/application/pet_sound.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';

/// Opens the game; resolves to the run's final score.
Future<int?> showPetQuestGame(BuildContext context, {required String name}) =>
    Navigator.of(context).push<int>(
      MaterialPageRoute<int>(
        fullscreenDialog: true,
        builder: (_) => PetQuestGame(name: name),
      ),
    );

/// The game's screen.
class PetQuestGame extends ConsumerStatefulWidget {
  /// Creates it.
  const new({
    required this.name,
    this.game,
    this.startedForTest = false,
    super.key,
  });

  /// The pet's name.
  final String name;

  /// A run set up by hand (tests, screenshots); null starts today's.
  final QuestGame? game;

  /// Skips the «touch to start» wait.
  final bool startedForTest;

  @override
  ConsumerState<PetQuestGame> createState() => _PetQuestGameState();
}

class _PetQuestGameState extends ConsumerState<PetQuestGame>
    with SingleTickerProviderStateMixin, AdFreePlay {
  late QuestGame _game = widget.game ?? _fresh();
  late final GameLoop _loop = GameLoop(this, _step);
  late final AppLeaveWatcher _watcher;
  late GameRound _round = GameRound(ref.read, ZadGame.zadoQuest);
  final ValueNotifier<int> _frame = ValueNotifier<int>(0);
  QuestParticles _particles = QuestParticles(enabled: true);
  Timer? _moodTimer;
  CompanionState _mood = CompanionState.happy;
  double _bannerFrom = 0;
  bool _started = false;
  bool _paused = false;
  bool _continued = false;
  bool _watching = false;
  bool _noAd = false;
  bool _patted = false;
  bool _newBest = false;
  int _bestBefore = 0;

  GameStatsController get _stats =>
      ref.read(gameStatsProvider(ZadGame.zadoQuest.id).notifier);

  QuestGame _fresh() => QuestGame(daySeed: questDaySeed(_stats.today()));

  @override
  void initState() {
    super.initState();
    _watcher = AppLeaveWatcher(_pause);
    _bestBefore = ref.read(gameStatsProvider(ZadGame.zadoQuest.id)).best;
    if (widget.startedForTest) _begin();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _particles = QuestParticles(
      enabled: !MediaQuery.disableAnimationsOf(context),
    );
  }

  @override
  void dispose() {
    _watcher.dispose();
    _moodTimer?.cancel();
    _loop.dispose();
    _frame.dispose();
    _round.dispose();
    super.dispose();
  }

  void _begin() {
    if (_started) return;
    _started = true;
    _loop.start();
  }

  void _mood2(CompanionState s, int millis) {
    _moodTimer?.cancel();
    setState(() => _mood = s);
    _moodTimer = Timer(Duration(milliseconds: millis), () {
      if (mounted && !_game.over) setState(() => _mood = CompanionState.happy);
    });
  }

  void _step(double dt) {
    if (_game.over) return;
    final events = _game.step(dt);
    _particles.step(dt);
    events.forEach(_onEvent);
    if (_game.over) {
      _onOver();
    } else {
      _frame.value++;
    }
  }

  void _onEvent(QuestEvent e) {
    final feet = _game.y;
    switch (e) {
      case QuestEvent.jump:
        unawaited(HapticFeedback.lightImpact());
        _particles.burst(_game.x, feet, const Color(0xFFFFFFFF), n: 5, up: 30);
      case QuestEvent.land:
        _particles.burst(_game.x, feet, const Color(0xFFE0D2B8), n: 4, up: 25);
      case QuestEvent.coin:
        unawaited(HapticFeedback.selectionClick());
        playPetSound(PetSound.cuteSqueak);
        _mood2(CompanionState.celebrating, 400);
      case QuestEvent.stomp:
        unawaited(HapticFeedback.mediumImpact());
        _particles.burst(_game.x, feet, const Color(0xFF8E5BD6), n: 10);
      case QuestEvent.hurt:
      case QuestEvent.fall:
        unawaited(HapticFeedback.mediumImpact());
        _mood2(CompanionState.sad, 700);
      case QuestEvent.flag:
        playPetSound(PetSound.purr);
        _bannerFrom = _game.time;
        _particles.burst(_game.x, feet, const Color(0xFFF2B632), n: 14);
        _mood2(CompanionState.celebrating, 900);
    }
  }

  void _pause() {
    if (!_started || _game.over || _paused || !_loop.running) return;
    _loop.stop();
    _game
      ..dir = 0
      ..releaseJump();
    setState(() => _paused = true);
  }

  void _resume() {
    setState(() => _paused = false);
    _loop.start();
  }

  void _onOver() {
    _loop.stop();
    unawaited(HapticFeedback.mediumImpact());
    _round.end(_game.score);
    _newBest =
        ref.read(gameStatsProvider(ZadGame.zadoQuest.id)).best > _bestBefore;
    // With «كمّل» still on offer the seeds wait: the run may go on.
    if (_continued || !ref.read(adsAllowedProvider)) {
      _pat();
      unawaited(_round.claim());
    }
    setState(() => _mood = CompanionState.sad);
  }

  void _pat() {
    if (_patted) return;
    _patted = true;
    ref.read(petCareProvider.notifier).pet();
    playPetSound(PetSound.purr);
  }

  void _press() {
    if (_game.over || _paused) return;
    if (!_started) setState(_begin);
    _game.pressJump();
  }

  void _setDir(int d) {
    if (_game.over || _paused) return;
    if (!_started) setState(_begin);
    _game.dir = d;
  }

  Future<void> _continue() async {
    final user = ref.read(sessionControllerProvider);
    if (_continued || _watching || user == null) return;
    setState(() {
      _watching = true;
      _noAd = false;
    });
    final outcome = await ref.read(rewardedAdsProvider).watch(userId: user);
    if (!mounted) return;
    if (outcome != RewardedOutcome.earned) {
      setState(() {
        _watching = false;
        _noAd = outcome == RewardedOutcome.unavailable;
      });
      return;
    }
    _game.resume();
    setState(() {
      _continued = true;
      _watching = false;
      _mood = CompanionState.happy;
    });
    _loop.start();
  }

  void _again() {
    _pat();
    unawaited(_round.claim());
    _round.dispose();
    setState(() {
      _round = GameRound(ref.read, ZadGame.zadoQuest);
      _game = _fresh();
      _bannerFrom = 0;
      _started = false;
      _continued = false;
      _watching = false;
      _noAd = false;
      _patted = false;
      _newBest = false;
      _bestBefore = ref.read(gameStatsProvider(ZadGame.zadoQuest.id)).best;
      _mood = CompanionState.happy;
    });
    _frame.value++;
  }

  void _leave() {
    _pat();
    unawaited(_round.claim());
    Navigator.of(context).pop(_game.score);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final stats = ref.watch(gameStatsProvider(ZadGame.zadoQuest.id));
    final best = math.max(stats.best, _game.over ? 0 : _bestBefore);
    final reduce = MediaQuery.disableAnimationsOf(context);
    final look = ref.watch(companionLookProvider) ?? const CompanionLook();
    final adsAllowed = ref.watch(adsAllowedProvider);
    return Scaffold(
      backgroundColor: ZadColors.surface,
      appBar: AppBar(
        leading: BackButton(onPressed: _leave),
        title: Text(l.questTitle(widget.name)),
      ),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            GameHud(
              score: () => _game.score,
              best: best,
              frame: _frame,
              scoreKey: const ValueKey<String>('quest-score'),
              extra: () => Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  _Lives(count: _game.lives),
                  const SizedBox(width: ZadSpacing.lg),
                  _Coins(count: _game.coinCount),
                ],
              ),
            ),
            Expanded(
              child: Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: QuestScene(
                      game: _game,
                      particles: _particles,
                      frame: _frame,
                      name: widget.name,
                      mood: _mood,
                      look: look,
                      reduceMotion: reduce,
                      started: _started,
                      bannerFrom: _bannerFrom,
                      onPress: _press,
                      onRelease: _game.releaseJump,
                      onDir: _setDir,
                    ),
                  ),
                  if (_paused)
                    Positioned.fill(child: GamePauseOverlay(onResume: _resume)),
                  if (_game.over)
                    Positioned.fill(
                      child: GameScrim(
                        child: GameEndCard(
                          round: _round,
                          stats: stats,
                          today: _stats.today(),
                          title: l.questOver(widget.name),
                          newBest: _newBest,
                          adsAllowed: adsAllowed,
                          onContinue: _continued ? null : _continue,
                          continueBusy: _watching,
                          continueNoAd: _noAd,
                          onAgain: _again,
                          onLeave: _leave,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The field: the painted scene, the companion standing on it, the two hold
/// buttons and the hint / level banner.
class QuestScene extends StatelessWidget {
  /// Creates it.
  const new({
    required this.game,
    required this.particles,
    required this.frame,
    required this.name,
    required this.mood,
    required this.look,
    required this.reduceMotion,
    required this.started,
    required this.bannerFrom,
    required this.onPress,
    required this.onRelease,
    required this.onDir,
    super.key,
  });

  /// The run.
  final QuestGame game;

  /// The puffs.
  final QuestParticles particles;

  /// Ticks on every frame.
  final Listenable frame;

  /// The pet's name.
  final String name;

  /// What the pet feels.
  final CompanionState mood;

  /// The user's own companion.
  final CompanionLook look;

  /// Reduced motion: still sky, no puffs, a still orb.
  final bool reduceMotion;

  /// The first touch was made.
  final bool started;

  /// Game time when the level banner went up.
  final double bannerFrom;

  /// A touch went down on the field.
  final VoidCallback onPress;

  /// The touch came up.
  final VoidCallback onRelease;

  /// A hold button: -1 left, 1 right, 0 let go.
  final void Function(int dir) onDir;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return LayoutBuilder(
      builder: (context, c) {
        final size = Size(c.maxWidth, c.maxHeight);
        final scale = size.height / QuestView.viewHeight;
        final orb = 44 * scale;
        return Stack(
          children: <Widget>[
            Positioned.fill(
              child: Semantics(
                button: true,
                label: l.questHint(name),
                child: Listener(
                  key: const ValueKey<String>('quest-field'),
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (_) => onPress(),
                  onPointerUp: (_) => onRelease(),
                  onPointerCancel: (_) => onRelease(),
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: QuestPainter(
                        game: game,
                        particles: particles,
                        repaint: frame,
                        parallax: !reduceMotion,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            ListenableBuilder(
              listenable: frame,
              builder: (_, _) {
                final v = QuestView(size, game);
                return Positioned(
                  left: v.sx(game.x) - orb / 2,
                  bottom: (game.y + QuestView.floorPad) * scale - 8 * scale,
                  width: orb,
                  height: orb,
                  child: IgnorePointer(
                    child: Opacity(
                      opacity:
                          game.mercy > 0 && (game.mercy * 10).floor().isEven
                          ? 0.45
                          : 1,
                      child: CompanionOrb(
                        state: mood,
                        size: orb,
                        look: look,
                        animated: !reduceMotion,
                      ),
                    ),
                  ),
                );
              },
            ),
            // Physical sides, as the field is: «left» stays on the left in RTL.
            Positioned(
              left: ZadSpacing.lg,
              bottom: ZadSpacing.lg,
              child: _HoldButton(
                key: const ValueKey<String>('quest-left'),
                label: l.questMoveLeft,
                icon: Icons.chevron_left,
                onDir: ({required down}) => onDir(down ? -1 : 0),
              ),
            ),
            Positioned(
              right: ZadSpacing.lg,
              bottom: ZadSpacing.lg,
              child: _HoldButton(
                key: const ValueKey<String>('quest-right'),
                label: l.questMoveRight,
                icon: Icons.chevron_right,
                onDir: ({required down}) => onDir(down ? 1 : 0),
              ),
            ),
            if (!started)
              Positioned(
                left: ZadSpacing.xl,
                right: ZadSpacing.xl,
                top: ZadSpacing.xl,
                child: IgnorePointer(
                  child: Text(
                    l.questHint(name),
                    key: const ValueKey<String>('quest-hint'),
                    textAlign: TextAlign.center,
                    style: ZadType.titleMedium.copyWith(color: ZadColors.slate),
                  ),
                ),
              ),
            ListenableBuilder(
              listenable: frame,
              builder: (_, _) {
                if (!started || game.time - bannerFrom > 2) {
                  return const SizedBox.shrink();
                }
                return Positioned(
                  left: ZadSpacing.xl,
                  right: ZadSpacing.xl,
                  top: ZadSpacing.xl,
                  child: IgnorePointer(
                    child: Text(
                      l.questLevel(game.levelIndex + 1),
                      key: const ValueKey<String>('quest-level'),
                      textAlign: TextAlign.center,
                      style: ZadType.titleLarge.copyWith(
                        color: ZadColors.slate,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }
}

/// A round button that is «on» while a finger is on it.
class _HoldButton extends StatelessWidget {
  const new({
    required this.label,
    required this.icon,
    required this.onDir,
    super.key,
  });

  final String label;
  final IconData icon;
  final void Function({required bool down}) onDir;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) => onDir(down: true),
      onPointerUp: (_) => onDir(down: false),
      onPointerCancel: (_) => onDir(down: false),
      child: Container(
        width: 56,
        height: 56,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: Color(0x66000000),
        ),
        child: Icon(
          icon,
          size: 36,
          color: ZadColors.surface,
          textDirection: TextDirection.ltr,
        ),
      ),
    ),
  );
}

/// Hearts left.
class _Lives extends StatelessWidget {
  const new({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.l10n.questLivesSemantics(count),
    excludeSemantics: true,
    child: Row(
      key: const ValueKey<String>('quest-lives'),
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (var i = 0; i < QuestGame.startLives; i++)
          Icon(
            i < count ? Icons.favorite : Icons.favorite_border,
            size: 20,
            color: i < count ? const Color(0xFFE53935) : ZadColors.textTertiary,
          ),
      ],
    ),
  );
}

/// Coins picked up this run.
class _Coins extends StatelessWidget {
  const new({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.l10n.runGameSeedsSemantics(count),
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const SeedIcon(),
        const SizedBox(width: ZadSpacing.xs),
        Text(
          '$count',
          key: const ValueKey<String>('quest-coins'),
          style: ZadType.titleSmall,
        ),
      ],
    ),
  );
}
