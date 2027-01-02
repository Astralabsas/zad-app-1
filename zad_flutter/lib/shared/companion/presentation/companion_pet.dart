/// رفيق زاد as a virtual pet on Home (owner, 2026-10-13): it sits on the
/// header's rule, wears its need on its face and colour (`pet_care.dart`),
/// says so in a small bubble now and then, and a tap opens its care sheet —
/// it talks, and the customer feeds it, gives it water and pets it.
///
/// It floats over every screen (owner, 2026-10-13: «عاوزو فلوتنج فوق البار»),
/// above the bottom bar by default, and the customer drags it to either side
/// (`app/shell/zad_pet_dock.dart` decides where it shows).
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_anim_icon.dart';
import 'package:zad/core/design/components/zad_idle_motion.dart';
import 'package:zad/core/design/components/zad_pulses.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_motion.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/alerts/application/local_reminders.dart';
import 'package:zad/shared/chat/domain/agent_screen.dart';
import 'package:zad/shared/companion/application/companion_controller.dart';
import 'package:zad/shared/companion/application/fourth_wall.dart';
import 'package:zad/shared/companion/application/pet_care_controller.dart';
import 'package:zad/shared/companion/domain/companion_catalog.dart';
import 'package:zad/shared/companion/domain/pet_care.dart';
import 'package:zad/shared/companion/domain/pet_meal.dart';
import 'package:zad/shared/companion/domain/pet_stories.dart';
import 'package:zad/shared/companion/presentation/companion_text.dart';
import 'package:zad/shared/companion/presentation/go_bubble.dart';
import 'package:zad/shared/companion/presentation/pet_ball_game.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/orb/application/companion_mood.dart';
import 'package:zad/shared/orb/application/pet_sound.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';
import 'package:zad/shared/settings/application/settings_controller.dart';
import 'package:zad/shared/transactions/application/transactions_controller.dart';

/// The mood a pet shows: the voice's while it runs (the customer started it
/// just now), else its own need.
CompanionState petMood(WidgetRef ref, PetCare care, DateTime now) {
  final voice = ref.watch(companionMoodProvider);
  if (voice == CompanionState.listening ||
      voice == CompanionState.focused ||
      voice == CompanionState.speaking) {
    return voice;
  }
  final zone = ref.watch(accountTimeZoneProvider);
  return care.mood(now, hour: petWallClock(zone, now).hour);
}

String _petName(BuildContext context, WidgetRef ref) =>
    companionName(context.l10n, ref.watch(companionProvider).value?.persona);

/// The badge a need wears over the head; null without one (sleepy has Zs).
ZadAnimKind? _needBadge(CompanionState mood) => switch (mood) {
  CompanionState.hungry => ZadAnimKind.apple,
  CompanionState.thirsty => ZadAnimKind.water,
  CompanionState.sad => ZadAnimKind.warning,
  _ => null,
};

/// The pet on the header. Nothing when signed out.
class CompanionHeaderPet extends ConsumerStatefulWidget {
  /// Creates it.
  const new({
    this.size = 56,
    this.bubbleBeside = false,
    this.bubbleAbove = false,
    this.onOpenVoice,
    this.onTalking,
    this.onBubbleHeight,
    this.gaze = Offset.zero,
    this.host,
    super.key,
  });

  /// A context under the app's Navigator, for what a tap opens.
  final BuildContext Function()? host;

  /// Its box.
  final double size;

  /// Where its eyes look, each axis -1..1; zero faces the customer.
  final Offset gaze;

  /// The bubble opens beside it, level with its feet (floating over the bar),
  /// instead of below: above it, it stood on the money card's figure.
  final bool bubbleBeside;

  /// The bubble opens over the bar (the floating pet at rest in its lane).
  final bool bubbleAbove;

  /// Told the height of the bubble opened over the bar.
  final ValueChanged<double>? onBubbleHeight;

  /// Opens the mic. Given, the pet's very first bubble on this phone sends
  /// the customer to try it, and a tap on that bubble opens it.
  final VoidCallback? onOpenVoice;

  /// Told when its bubble opens (true) and closes (false).
  final ValueChanged<bool>? onTalking;

  /// The device-box flag: the first-mic bubble was said once.
  static const String micHintKey = 'pet_mic_hint_seen';

  /// When the pet last saw the customer (ZAD_PLAN ٥.٢), in the device box.
  static const String lastSeenKey = 'pet_last_seen';

  /// The account-clock day the morning's dream was told.
  static const String dreamDayKey = 'pet_dream_day';

  /// When the weekly word was said.
  static const String weeklyAtKey = 'pet_weekly_at';

  /// The account-clock day of the last invite to play.
  static const String gameInviteDayKey = 'pet_game_invite_day';

  /// Forgets the last unprompted bubble, so a test starts fresh.
  @visibleForTesting
  static void resetNudge() => _CompanionHeaderPetState._lastNudge = null;

  @override
  ConsumerState<CompanionHeaderPet> createState() => _CompanionHeaderPetState();
}

class _CompanionHeaderPetState extends ConsumerState<CompanionHeaderPet>
    with SingleTickerProviderStateMixin {
  /// One unprompted bubble per half hour, across tab switches and rebuilds.
  static DateTime? _lastNudge;

  /// Taps in the current burst (ZAD_PLAN ٥.٢); a pause of
  /// [tapBurstWindow] starts over. Timers, not clocks, so tests drive them.
  int _burst = 0;
  Timer? _burstEnd;

  /// The bubble has been up long enough for a second tap to mean «open».
  bool _bubbleRead = false;
  Timer? _bubbleReadTimer;

  final OverlayPortalController _bubble = OverlayPortalController();
  final LayerLink _link = LayerLink();

  /// A tap's hop: up and back with a small stretch (ZAD_PLAN ٥.١).
  late final AnimationController _hop = AnimationController(
    vsync: this,
    duration: ZadDuration.settle,
  );
  late final AppLifecycleListener _life;
  Timer? _tick;
  Timer? _hide;
  String _line = '';

  /// The bubble up now is the first-mic one: a tap opens the mic.
  bool _micHint = false;

  /// The bubble up now invites to play: a tap opens the games.
  bool _gameInvite = false;

  /// Waiting for another speaker to finish before saying something unprompted.
  Timer? _later;

  @override
  void initState() {
    super.initState();
    // Hunger and thirst move by the minute; the face follows.
    _tick = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
    _life = AppLifecycleListener(onResume: _onShown, onPause: _markSeen);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onShown());
  }

  @override
  void dispose() {
    _tick?.cancel();
    _hide?.cancel();
    _burstEnd?.cancel();
    _bubbleReadTimer?.cancel();
    _later?.cancel();
    _life.dispose();
    _hop.dispose();
    super.dispose();
  }

  /// The last time the pet saw the customer, then now.
  Duration? _awayAndMark(DateTime now) {
    try {
      final box = ref.read(localStoreProvider).device;
      final last = DateTime.tryParse(
        box.get(CompanionHeaderPet.lastSeenKey) ?? '',
      );
      unawaited(
        box.put(CompanionHeaderPet.lastSeenKey, now.toUtc().toIso8601String()),
      );
      return last == null ? null : now.difference(last);
    } on Object {
      return null; // No store (a test host).
    }
  }

  /// ZAD_PLAN ٥.٣: the morning's dream, once a day, else the weekly word,
  /// once in seven days — each from real data, or nothing.
  String? _story(DateTime now) {
    try {
      final box = ref.read(localStoreProvider).device;
      final zone = ref.read(accountTimeZoneProvider);
      final wall = petWallClock(zone, now);
      final stage =
          ref.read(companionProvider).value?.stage ?? CompanionStage.seed;
      final today =
          '${wall.year}-${wall.month.toString().padLeft(2, '0')}-'
          '${wall.day.toString().padLeft(2, '0')}';
      if (isDreamHour(wall.hour) &&
          box.get(CompanionHeaderPet.dreamDayKey) != today) {
        final y = wall.subtract(const Duration(days: 1));
        final yesterday = ref.read(transactionsControllerProvider).rows.where((
          t,
        ) {
          final d = petWallClock(zone, t.createdAt);
          return d.year == y.year && d.month == y.month && d.day == y.day;
        }).toList();
        final dream = PetStories.dream(
          context.l10n,
          yesterday: yesterday,
          stage: stage,
        );
        if (dream != null) {
          unawaited(box.put(CompanionHeaderPet.dreamDayKey, today));
          return dream;
        }
      }
      final week = ref.read(companionProvider).value?.week;
      final last = DateTime.tryParse(
        box.get(CompanionHeaderPet.weeklyAtKey) ?? '',
      );
      if (week != null &&
          (last == null || now.difference(last) >= const Duration(days: 7))) {
        unawaited(
          box.put(
            CompanionHeaderPet.weeklyAtKey,
            now.toUtc().toIso8601String(),
          ),
        );
        return PetStories.weekly(
          context.l10n,
          days: week.days,
          goal: week.goal,
          stage: stage,
        );
      }
    } on Object catch (e) {
      debugPrint('[pet] no story: $e');
    }
    return null;
  }

  void _markSeen() {
    if (mounted) _awayAndMark(ref.read(petClockProvider)());
  }

  void _onShown() {
    if (!mounted) return;
    final care = ref.read(petCareProvider);
    // Back in the app: the reminder moves to the next real need.
    unawaited(ref.read(localRemindersProvider).syncCompanionCare(care));
    if (care == null) return;
    // Zado in the scene is speaking: one voice at a time.
    if (ref.read(zadFourthWallProvider).takenFrom(this)) {
      _later?.cancel();
      _later = Timer(ZadFourthWall.lineTime, _onShown);
      return;
    }
    final now = ref.read(petClockProvider)();
    final away = _awayAndMark(now);
    if (_sayMicHint(now)) return;
    final last = _lastNudge;
    if (last != null && now.difference(last) < const Duration(minutes: 30)) {
      return;
    }
    // ZAD_PLAN ٥.٢: time away, then the clock — quietly, no sound.
    final hour = petWallClock(ref.read(accountTimeZoneProvider), now).hour;
    final wall = ref.read(zadFourthWallProvider);
    final l10n = context.l10n;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final aside =
        wall.lineFor(
          FourthWallEvent.awayHours,
          l10n: l10n,
          away: away,
          reducedMotion: reduced,
          speaker: this,
        ) ??
        wall.lineFor(
          FourthWallEvent.clockHour,
          l10n: l10n,
          hour: hour,
          reducedMotion: reduced,
          speaker: this,
        );
    final story = aside ?? _story(now);
    if (story != null) {
      _lastNudge = now;
      _say(story);
      return;
    }
    final mood = ref.read(petCareProvider.notifier).moodNow();
    // Quietly: no sound unless tapped, and nothing at night.
    if (mood == CompanionState.sleepy) return;
    if (!mood.isNeed) {
      _inviteToPlay(now);
      return;
    }
    _lastNudge = now;
    _say(
      PetLines.forMood(
        context.l10n,
        mood,
        name: companionName(
          context.l10n,
          ref.read(companionProvider).value?.persona,
        ),
        loggedToday: true,
      ),
    );
  }

  /// A content pet with nothing else to say asks for a game: once a day at
  /// most, never in the quiet hours, and not with its calls switched off.
  void _inviteToPlay(DateTime now) {
    try {
      final settings = ref.read(settingsControllerProvider).settings;
      if (!(settings?.petCallsEnabled ?? true)) return;
      final box = ref.read(localStoreProvider).device;
      final wall = petWallClock(ref.read(accountTimeZoneProvider), now);
      final today = '${wall.year}-${wall.month}-${wall.day}';
      if (box.get(CompanionHeaderPet.gameInviteDayKey) == today) return;
      final line = ref
          .read(zadFourthWallProvider)
          .lineFor(
            FourthWallEvent.gameInvite,
            l10n: context.l10n,
            hour: wall.hour,
            reducedMotion: MediaQuery.disableAnimationsOf(context),
            speaker: this,
          );
      if (line == null) return;
      unawaited(box.put(CompanionHeaderPet.gameInviteDayKey, today));
      _lastNudge = now;
      _say(line, game: true);
    } on Object catch (e) {
      debugPrint('[pet] no game invite: $e');
    }
  }

  /// The first time Home opens: send the customer to try the mic, once.
  bool _sayMicHint(DateTime now) {
    if (widget.onOpenVoice == null) return false;
    final device = ref.read(localStoreProvider).device;
    if (device.get(CompanionHeaderPet.micHintKey) != null) return false;
    unawaited(device.put(CompanionHeaderPet.micHintKey, 'true'));
    _lastNudge = now;
    _say(context.l10n.petFirstMicHint, mic: true);
    return true;
  }

  /// The engine's line for [event], for this pet to [_say]; null while it is
  /// held back, while the pet is already talking, or with reduced motion.
  String? _asideFor(FourthWallEvent event) {
    if (!mounted || _bubble.isShowing) return null;
    return ref
        .read(zadFourthWallProvider)
        .lineFor(
          event,
          l10n: context.l10n,
          reducedMotion: MediaQuery.disableAnimationsOf(context),
          speaker: this,
        );
  }

  void _say(String line, {bool mic = false, bool game = false}) {
    ref.read(zadFourthWallProvider).hold(this);
    _micHint = mic;
    _gameInvite = game;
    _bubbleRead = false;
    _bubbleReadTimer?.cancel();
    _bubbleReadTimer = Timer(
      const Duration(milliseconds: 600),
      () => _bubbleRead = true,
    );
    setState(() => _line = line);
    _bubble.show();
    widget.onTalking?.call(true);
    _hide?.cancel();
    _hide = Timer(const Duration(seconds: 5), () {
      if (!mounted) return;
      _bubble.hide();
      widget.onTalking?.call(false);
    });
  }

  /// A tap (ZAD_PLAN ٥.١): the pet hops and says how it is, from its real
  /// state. While it is talking, a second tap — or one on the bubble — opens
  /// the care sheet, so feeding stays one tap away.
  void _poke(CompanionState mood) {
    _burst++;
    _burstEnd?.cancel();
    _burstEnd = Timer(tapBurstWindow, () => _burst = 0);
    final poked = ref
        .read(zadFourthWallProvider)
        .lineFor(
          FourthWallEvent.repeatedPetTap,
          l10n: context.l10n,
          count: _burst,
          reducedMotion: MediaQuery.disableAnimationsOf(context),
          speaker: this,
        );
    if (poked == null && _burst >= tapBurstMin) {
      // Still poking, but Zado is holding his tongue (gap, cap, or off): it
      // only hops; a burst never opens the care sheet.
      unawaited(HapticFeedback.selectionClick());
      _hop.forward(from: 0);
      return;
    }
    if (poked != null) {
      // A burst: it says so instead of opening the sheet (ZAD_PLAN ٥.٢).
      unawaited(HapticFeedback.mediumImpact());
      playPetSound(PetSound.cuteSqueak);
      _hop.forward(from: 0);
      _say(poked);
      return;
    }
    if (_bubble.isShowing) {
      if (_bubbleRead) {
        _open(mood);
        return;
      }
      // Tapping fast is poking, not asking for the sheet: it just hops.
      unawaited(HapticFeedback.selectionClick());
      _hop.forward(from: 0);
      return;
    }
    unawaited(HapticFeedback.selectionClick());
    // While Zado in the scene is talking, the pet only hops.
    if (ref.read(zadFourthWallProvider).takenFrom(this)) {
      _hop.forward(from: 0);
      return;
    }
    playPetSound(
      mood == CompanionState.sad ? PetSound.whimper : PetSound.babble,
    );
    _hop.forward(from: 0);
    _say(
      PetLines.forMood(
        context.l10n,
        mood,
        name: companionName(
          context.l10n,
          ref.read(companionProvider).value?.persona,
        ),
        loggedToday: true,
      ),
    );
  }

  void _open(CompanionState mood) {
    _hide?.cancel();
    _bubble.hide();
    widget.onTalking?.call(false);
    unawaited(HapticFeedback.selectionClick());
    if (_micHint && widget.onOpenVoice != null) {
      _micHint = false;
      widget.onOpenVoice!();
      return;
    }
    if (_gameInvite) {
      _gameInvite = false;
      unawaited(ZadScreens.showGamesHub(widget.host?.call() ?? context));
      return;
    }
    playPetSound(
      mood == CompanionState.sad ? PetSound.whimper : PetSound.babble,
    );
    unawaited(showCompanionCareSheet(widget.host?.call() ?? context));
  }

  @override
  Widget build(BuildContext context) {
    final care = ref.watch(petCareProvider);
    if (care == null) return const SizedBox.shrink();
    final mood = petMood(ref, care, ref.watch(petClockProvider)());
    final badge = _needBadge(mood);
    final name = _petName(context, ref);
    return CompositedTransformTarget(
      link: _link,
      child: OverlayPortal(
        controller: _bubble,
        overlayChildBuilder: (overlay) {
          // Grows inward: toward the middle of the screen, away from the
          // nearest edge, so it is never cut (the pet stands by either side).
          final spot = context.findRenderObject();
          final growsRight = spot is RenderBox && spot.attached && spot.hasSize
              ? spot.localToGlobal(spot.size.center(Offset.zero)).dx <
                    MediaQuery.sizeOf(overlay).width / 2
              : Directionality.of(overlay) == TextDirection.rtl;
          // Beside the pet it takes only the room left on that side.
          final beside = widget.bubbleBeside;
          final above = widget.bubbleAbove;
          var maxWidth = _HeaderBubble.width;
          if (beside && spot is RenderBox && spot.attached && spot.hasSize) {
            final left = spot.localToGlobal(Offset.zero).dx;
            final room = growsRight
                ? MediaQuery.sizeOf(overlay).width - left - spot.size.width
                : left;
            maxWidth = (room + _tuck - ZadSpacing.sm).clamp(
              _HeaderBubble.minWidth,
              _HeaderBubble.besideWidth,
            );
          }
          if (above) {
            // Fixed over the bar, in the room the bar keeps: tied to the pet
            // it would bob and hop onto the page's buttons.
            return Align(
              alignment: AlignmentDirectional.bottomEnd,
              child: Padding(
                padding: EdgeInsets.only(
                  left: ZadSpacing.sm,
                  right: ZadSpacing.sm,
                  bottom:
                      MediaQuery.paddingOf(overlay).bottom +
                      CompanionFloatingPet.barHeight +
                      ZadSpacing.xs,
                ),
                child: _Measured(
                  onHeight: (h) => widget.onBubbleHeight?.call(h),
                  child: _HeaderBubble(
                    text: _line,
                    rtl: growsRight,
                    compact: true,
                    maxWidth: _HeaderBubble.width,
                    onTap: () => _open(mood),
                  ),
                ),
              ),
            );
          }
          return Align(
            alignment: AlignmentDirectional.topStart,
            child: CompositedTransformFollower(
              link: _link,
              showWhenUnlinked: false,
              targetAnchor: beside
                  ? (growsRight ? Alignment.bottomRight : Alignment.bottomLeft)
                  : (growsRight ? Alignment.bottomLeft : Alignment.bottomRight),
              followerAnchor: beside
                  ? (growsRight ? Alignment.bottomLeft : Alignment.bottomRight)
                  : (growsRight ? Alignment.topLeft : Alignment.topRight),
              offset: beside
                  ? Offset(growsRight ? -_tuck : _tuck, 0)
                  : const Offset(0, ZadSpacing.xs),
              child: _HeaderBubble(
                text: _line,
                rtl: growsRight,
                compact: beside,
                maxWidth: maxWidth,
                onTap: () => _open(mood),
              ),
            ),
          );
        },
        child: DragTarget<PetMeal>(
          onAcceptWithDetails: (d) => _eat(d.data),
          builder: (_, waiting, _) => AnimatedScale(
            scale: waiting.isEmpty ? 1 : 1.18,
            duration: ZadDuration.quick,
            curve: ZadCurves.springy,
            child: _body(mood, badge, name),
          ),
        ),
      ),
    );
  }

  /// An expense dropped on it (ZAD_PLAN ٥.٣): logged, and a meal.
  void _eat(PetMeal meal) {
    meal.log();
    final outcome = ref.read(petCareProvider.notifier).feed();
    unawaited(HapticFeedback.mediumImpact());
    playPetSound(PetSound.munch);
    _hop.forward(from: 0);
    _say(
      outcome == PetCareOutcome.full
          ? context.l10n.petLoggedFull
          : context.l10n.petLoggedYum,
    );
  }

  /// How far a bubble beside it overlaps the empty edge of its box.
  double get _tuck => widget.size * 0.1;

  Widget _body(CompanionState mood, ZadAnimKind? badge, String name) =>
      Semantics(
        button: true,
        label: context.l10n.petCareSemantics(
          name,
          companionMoodText(context.l10n, mood),
        ),
        excludeSemantics: true,
        child: SizedBox.square(
          dimension: widget.size,
          child: Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              AnimatedBuilder(
                animation: _hop,
                builder: (_, child) {
                  final up = math.sin(_hop.value * math.pi);
                  return Transform.translate(
                    offset: Offset(0, -widget.size * 0.25 * up),
                    child: Transform.scale(
                      scaleX: 1 - 0.05 * up,
                      scaleY: 1 + 0.07 * up,
                      child: child,
                    ),
                  );
                },
                child: CompanionOrb(
                  state: mood,
                  size: widget.size,
                  animated: !MediaQuery.disableAnimationsOf(context),
                  gaze: widget.gaze,
                  onTap: () => _poke(mood),
                ),
              ),
              if (badge != null)
                PositionedDirectional(
                  top: -2,
                  end: -4,
                  child: IgnorePointer(
                    // The pulse holds still with reduced motion.
                    child: TickerMode(
                      enabled: !MediaQuery.disableAnimationsOf(context),
                      child: ZadDotPulse(
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: ZadColors.surface,
                            shape: BoxShape.circle,
                            border: Border.all(color: ZadColors.outline),
                          ),
                          child: ZadAnimIcon(badge, size: 14),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
}

/// The colour of the glow under the pet: its need, or its joy.
Color _moodGlow(CompanionState mood) => switch (mood) {
  CompanionState.hungry => const Color(0xFFFF9F43),
  CompanionState.thirsty => const Color(0xFF4FC3F7),
  CompanionState.sad => const Color(0xFF9E9E9E),
  CompanionState.sleepy => const Color(0xFF9575CD),
  CompanionState.happy || CompanionState.celebrating => const Color(0xFFFFD54F),
  _ => ZadColors.forestEmerald,
};

/// The pet floating above the bottom bar on every screen (owner, 2026-10-13:
/// «اكبر شوية واقدر احركو… يبقى اكتف»; again 2026-12-04: «رجع زادو فوق البار»,
/// after a day docked on Home's title). It fills the box it is given and
/// lives anywhere in it: dragged with a finger, it leans into the move and
/// lands with a hop, and parks on the nearer side, where it stays — next
/// launch too. A glow in its mood's colour breathes under it, and it bobs
/// while it waits.
///
/// It knows the customer is there (owner, 2026-12-01): its eyes go to where
/// the screen is touched, after a quiet while it knocks on the glass or hides
/// at the side and comes back, and it remarks on being moved and on a
/// transaction just logged. Every remark and the move that goes with it come
/// from `ZadFourthWall`, so they are throttled and off in kids mode, with the
/// setting off and with reduced motion.
class CompanionFloatingPet extends ConsumerStatefulWidget {
  /// Creates it.
  const new({
    this.size = 74,
    this.onOpenVoice,
    this.host,
    this.visible = true,
    this.reading,
    this.bottomClear = 72,
    this.onGo,
    this.onBank,
    this.onShell = true,
    this.onRoom,
    super.key,
  });

  /// The bar's lane is on screen. Off it (a pushed page) a resting pet is
  /// not drawn: it would stand on the page's buttons.
  final bool onShell;

  /// Told the height to keep free over the bar for the resting pet's bubble.
  final ValueChanged<double>? onRoom;

  /// Opens the screen the «تعالى نروح» bubble names; null shows no bubble.
  final void Function(AgentScreen screen)? onGo;

  /// Opens the bank-reading enable screen from Zado's «البنك وقف» bubble.
  final VoidCallback? onBank;

  /// Its box.
  final double size;

  /// Opens the mic: the pet's first bubble points the customer to it.
  final VoidCallback? onOpenVoice;

  /// A context under the app's Navigator, for what the pet opens. Null when
  /// the pet itself stands under it.
  final BuildContext Function()? host;

  /// False while the app has hidden it (a sheet, the camera, a game): it
  /// neither knocks nor remarks then.
  final bool visible;

  /// True while a list is being read down: it steps out of the way.
  final ValueListenable<bool>? reading;

  /// Never moved, it is this small and rests in the bottom bar's lane on the
  /// end side; the bar leaves [laneBox] free for it.
  static const double laneSize = 52;

  /// The resting pet's box: the width the bar gives up.
  static const double laneBox = laneSize + ZadSpacing.lg;

  /// Under the resting box, so it sits level with the bar's pill.
  static const double laneBottom = 6;

  /// The bar's height: the resting pet's bubbles open just above it.
  static const double barHeight = 80;

  /// Dropped this near the lane's centre, it goes back to rest.
  static const double snapRadius = 48;

  /// Free room kept under a moved pet at its lowest.
  final double bottomClear;

  /// Where it was left, as fractions of the box (device box key). A new name
  /// since the lane: a spot saved before it starts at rest once.
  static const String positionKey = 'pet_float_spot';

  /// A screen untouched this long gets a knock or a hide-and-seek.
  static const Duration idleAfter = Duration(seconds: 40);

  @override
  ConsumerState<CompanionFloatingPet> createState() =>
      _CompanionFloatingPetState();
}

class _CompanionFloatingPetState extends ConsumerState<CompanionFloatingPet>
    with TickerProviderStateMixin {
  late final AnimationController _bob = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );
  late final AnimationController _hop = AnimationController(
    vsync: this,
    duration: ZadDuration.settle,
  );

  /// Where the customer left it, as fractions of the free room: (1, 1) is the
  /// bottom-right corner. Null until it is moved.
  Offset? _spot;

  /// Never moved, it rests in the bar's lane ([CompanionFloatingPet.laneBox])
  /// on the end side, clear of every page; a first drag lifts it from there.
  Offset get _at =>
      _spot ??
      Offset(Directionality.of(context) == TextDirection.rtl ? 0 : 1, 1);

  double _lean = 0;

  /// Its top left corner while a finger holds it.
  Offset? _drag;
  bool get _dragging => _drag != null;
  bool _talking = false;

  /// The heights of the two bubbles at rest, for [CompanionFloatingPet.onRoom].
  double _goHeight = 0;
  double _sayHeight = 0;

  void _room() {
    if (!mounted) return;
    final height = math.max(_goHeight, _sayHeight);
    widget.onRoom?.call(
      _spot == null && height > 0 ? height + ZadSpacing.sm : 0,
    );
  }

  /// How much of its box a quiet pet at a side keeps off the screen, so it
  /// stands less on the page. At 0.45 its face was past the edge and it did
  /// not read as Zado (render, 2026-12-04).
  static const double _tuck = 0.2;

  final GlobalKey<_CompanionHeaderPetState> _pet =
      GlobalKey<_CompanionHeaderPetState>();

  /// The knock or the hide, once through.
  late final AnimationController _act = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );
  bool _hiding = false;
  bool _hideNext = false;
  Timer? _idle;
  Timer? _lookBack;
  Timer? _remark;
  Offset _gaze = Offset.zero;

  /// Whether it may act alive at all (the engine's own switches).
  bool get _awake =>
      !MediaQuery.disableAnimationsOf(context) &&
      ref.read(fourthWallEnabledProvider) &&
      !ref.read(kidsModeActiveProvider);

  /// The customer sees it: not hidden, and nothing open over it.
  bool get _inView =>
      widget.visible &&
      (widget.onShell || _spot != null) &&
      (ModalRoute.of(context)?.isCurrent ?? true);

  void _armIdle() {
    _idle?.cancel();
    if (!ZadIdleMotion.loops || !_awake) return;
    _idle = Timer(CompanionFloatingPet.idleAfter, _onIdle);
  }

  void _onIdle() {
    if (!mounted) return;
    if (_awake && _inView && !_dragging) {
      final hide = _hideNext;
      final pet = _pet.currentState;
      final line = pet?._asideFor(
        hide ? FourthWallEvent.peek : FourthWallEvent.longIdle,
      );
      if (pet != null && line != null) {
        _hideNext = !hide;
        _hiding = hide;
        unawaited(HapticFeedback.lightImpact());
        // Back from hiding first, then the word; a knock talks as it knocks.
        if (!hide) pet._say(line);
        unawaited(
          _act.forward(from: 0).then((_) {
            if (mounted && hide) pet._say(line);
          }),
        );
      }
    }
    _armIdle();
  }

  /// Every touch anywhere: the eyes follow it, and the quiet starts over.
  /// It only watches; the touch goes where it was going.
  void _onPointer(PointerEvent event) {
    if (event is! PointerDownEvent || !mounted) return;
    _armIdle();
    if (!_awake || !_inView) return;
    final box = _pet.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return;
    final to = event.position - box.localToGlobal(box.size.center(Offset.zero));
    setState(() {
      _gaze = Offset(
        (to.dx / 120).clamp(-1.0, 1.0),
        (to.dy / 120).clamp(-1.0, 1.0),
      );
    });
    _lookBack?.cancel();
    _lookBack = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _gaze = Offset.zero);
    });
  }

  /// A row this phone has just written: a word once its sheet has closed.
  void _onRows(TransactionsView? before, TransactionsView now) {
    if (before == null) return;
    final seen = <String>{for (final r in before.rows) r.id};
    if (!now.rows.any((r) => r.isPending && !seen.contains(r.id))) return;
    _remark?.cancel();
    _remark = Timer(const Duration(milliseconds: 1200), () {
      if (!mounted || !_awake || !_inView) return;
      final pet = _pet.currentState;
      final line = pet?._asideFor(FourthWallEvent.spendLogged);
      if (line != null) pet!._say(line);
    });
  }

  @override
  void initState() {
    super.initState();
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
    try {
      ref.listenManual<TransactionsView>(
        transactionsControllerProvider,
        _onRows,
      );
    } on Object catch (e) {
      debugPrint('[pet] no transactions to watch: $e');
    }
    try {
      final raw = ref
          .read(localStoreProvider)
          .device
          .get(CompanionFloatingPet.positionKey);
      final parts = raw?.split(',');
      if (parts != null && parts.length == 2) {
        final x = double.tryParse(parts[0]);
        final y = double.tryParse(parts[1]);
        if (x != null && y != null) {
          _spot = Offset(x.clamp(0.0, 1.0), y.clamp(0.0, 1.0));
        }
      }
    } on Object catch (e) {
      debugPrint('[pet] no stored spot: $e');
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Still with reduced motion (and in tests, ZadIdleMotion).
    if (MediaQuery.disableAnimationsOf(context) || !ZadIdleMotion.loops) {
      _bob
        ..stop()
        ..value = 0.5;
    } else if (!_bob.isAnimating) {
      _bob.repeat(reverse: true);
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _gaze = Offset.zero;
      _act.value = 0;
    }
    _armIdle();
  }

  @override
  void dispose() {
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    _idle?.cancel();
    _lookBack?.cancel();
    _remark?.cancel();
    _act.dispose();
    _bob.dispose();
    _hop.dispose();
    final onRoom = widget.onRoom;
    if (onRoom != null) scheduleMicrotask(() => onRoom(0));
    super.dispose();
  }

  /// Follows the finger over the whole area, the lane included; [from] is
  /// where its box stood when the finger took it.
  void _move(DragUpdateDetails d, Offset from, Size area) {
    final box = widget.size + ZadSpacing.lg;
    final at = (_drag ?? from) + d.delta;
    setState(() {
      _drag = Offset(
        at.dx.clamp(0.0, math.max(0, area.width - box)),
        at.dy.clamp(
          0.0,
          math.max(0, area.height - box - CompanionFloatingPet.laneBottom),
        ),
      );
      _lean = (d.delta.dx / 40).clamp(-0.25, 0.25);
    });
  }

  void _drop(Size area) {
    final at = _drag;
    if (at == null) return;
    final moved = _pet.currentState?._asideFor(FourthWallEvent.petMoved);
    if (moved != null) _pet.currentState!._say(moved);
    final box = widget.size + ZadSpacing.lg;
    const half = CompanionFloatingPet.laneBox / 2;
    final lane = Offset(
      Directionality.of(context) == TextDirection.rtl
          ? half
          : area.width - half,
      area.height - CompanionFloatingPet.laneBottom - half,
    );
    final home =
        (at + Offset(box / 2, box / 2) - lane).distance <=
        CompanionFloatingPet.snapRadius;
    final width = area.width - box;
    final height = area.height - box - widget.bottomClear;
    setState(() {
      _drag = null;
      _lean = 0;
      // Parked on the nearer side: left in the middle it stood on the page.
      _spot = home
          ? null
          : Offset(
              at.dx < width / 2 ? 0 : 1,
              height <= 0 ? 0 : (at.dy / height).clamp(0.0, 1.0),
            );
    });
    _room();
    unawaited(HapticFeedback.lightImpact());
    if (!MediaQuery.disableAnimationsOf(context)) _hop.forward(from: 0);
    try {
      final device = ref.read(localStoreProvider).device;
      final spot = _spot;
      unawaited(
        spot == null
            ? device.delete(CompanionFloatingPet.positionKey)
            : device.put(
                CompanionFloatingPet.positionKey,
                '${spot.dx.toStringAsFixed(3)},${spot.dy.toStringAsFixed(3)}',
              ),
      );
    } on Object catch (e) {
      debugPrint('[pet] spot not saved: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final care = ref.watch(petCareProvider);
    if (care == null) return const SizedBox.shrink();
    final glow = _moodGlow(petMood(ref, care, ref.watch(petClockProvider)()));
    return LayoutBuilder(
      builder: (context, c) {
        final resting = _spot == null && _drag == null;
        final area = c.biggest;
        final size = resting ? CompanionFloatingPet.laneSize : widget.size;
        final box = size + ZadSpacing.lg;
        final room = Size(
          (c.maxWidth - box).clamp(0.0, double.infinity),
          // Clear of the bottom bar's edge: it stood on «نهارك سعيد».
          (c.maxHeight - box - widget.bottomClear).clamp(0.0, double.infinity),
        );
        // At a side and quiet, it only peeks; it comes out to talk or move.
        final side = _at.dx < 0.1 ? -1 : (_at.dx > 0.9 ? 1 : 0);
        // In the lane it covers nothing, so it neither tucks nor steps aside.
        final tucked = !resting && side != 0 && !_dragging && !_talking;
        final petLeft = _drag?.dx ?? _at.dx * room.width;
        final petTop =
            _drag?.dy ??
            (resting
                ? c.maxHeight - box - CompanionFloatingPet.laneBottom
                : _at.dy * room.height);
        // Where a finger that takes it finds its box, at the dragged size.
        final held =
            Offset(petLeft, petTop) +
            Offset(box - widget.size, box - widget.size) / 2 -
            const Offset(ZadSpacing.lg / 2, ZadSpacing.lg / 2);
        final go = widget.onGo;
        final stack = Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            // Both open over the bar: one at a time.
            if (go != null && resting && !_talking)
              Positioned(
                left:
                    ZadSpacing.sm +
                    _at.dx *
                        math.max(
                          0,
                          c.maxWidth - GoBubble.width - ZadSpacing.sm * 2,
                        ),
                bottom: CompanionFloatingPet.barHeight + ZadSpacing.xs,
                width: GoBubble.width,
                child: _Measured(
                  onHeight: (h) {
                    _goHeight = h;
                    _room();
                  },
                  child: GoBubble(onGo: go, onBank: widget.onBank),
                ),
              )
            else if (go != null && !resting && !_dragging)
              Positioned(
                // Over the pet; beside it near the top, where under it stood
                // on the page's money.
                left:
                    (_at.dx * room.width +
                            (petTop >= 56
                                ? box / 2 - GoBubble.width / 2
                                : (_at.dx < 0.5 ? box : -GoBubble.width)))
                        .clamp(0, math.max(0, c.maxWidth - GoBubble.width)),
                top: petTop < 56 ? math.max(0, petTop - 8) : petTop - 52,
                width: GoBubble.width,
                child: GoBubble(onGo: go, onBank: widget.onBank),
              ),
            Positioned(
              // Keyed: the bubble before it comes and goes.
              key: const ValueKey<String>('pet-slot'),
              left: petLeft,
              top: petTop,
              width: box,
              height: box,
              // While a page is read it tucks into the nearer side, peeking.
              child: AnimatedSlide(
                offset: Offset(tucked ? side * _tuck : 0, 0),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : ZadDuration.quick,
                curve: ZadCurves.standard,
                child: _AsideWhileReading(
                  reading: resting ? null : widget.reading,
                  offset: Offset(tucked ? 0 : (_at.dx < 0.5 ? -0.3 : 0.3), 0),
                  child: GestureDetector(
                    key: const ValueKey<String>('pet-floating-drag'),
                    behavior: HitTestBehavior.translucent,
                    onPanUpdate: (d) => _move(d, held, area),
                    onPanEnd: (_) => _drop(area),
                    onPanCancel: () => _drop(area),
                    child: RepaintBoundary(
                      child: AnimatedBuilder(
                        animation: Listenable.merge(<Listenable>[
                          _bob,
                          _hop,
                          _act,
                        ]),
                        builder: (_, child) {
                          final bob = _dragging
                              ? 0.0
                              : -4 + 8 * Curves.easeInOut.transform(_bob.value);
                          // A hop on landing: up and back, a small squash.
                          final hop = math.sin(_hop.value * math.pi);
                          final breathe = 0.85 + 0.15 * _bob.value;
                          final t = _act.value;
                          // Two knocks: twice up against the glass.
                          final knock = _hiding
                              ? 0.0
                              : math
                                    .max(0, math.sin(t * math.pi * 4))
                                    .toDouble();
                          // Out past the nearer side, a beat, and back.
                          final gone = _hiding
                              ? (math.min(t, 1 - t) / 0.35).clamp(0.0, 1.0)
                              : 0.0;
                          final aside =
                              (_at.dx < 0.5 ? -1 : 1) * box * 0.85 * gone;
                          return Stack(
                            alignment: Alignment.center,
                            clipBehavior: Clip.none,
                            children: <Widget>[
                              // The glow on the floor, in the mood's colour.
                              Positioned(
                                bottom: 0,
                                child: IgnorePointer(
                                  child: Transform.scale(
                                    scaleX: breathe,
                                    child: RepaintBoundary(
                                      child: Container(
                                        width: size * 0.8,
                                        height: ZadSpacing.md,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            ZadRadii.card,
                                          ),
                                          boxShadow: <BoxShadow>[
                                            BoxShadow(
                                              color: glow.withValues(
                                                alpha: 0.55,
                                              ),
                                              blurRadius: 18,
                                              spreadRadius: 2,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Transform.translate(
                                key: const ValueKey<String>(
                                  'pet-floating-body',
                                ),
                                offset: Offset(aside, bob - 18 * hop),
                                child: Transform.rotate(
                                  angle: _lean,
                                  child: Transform.scale(
                                    scale: _dragging
                                        ? 1.12
                                        : 1 + 0.06 * hop + 0.22 * knock,
                                    child: child,
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                        child: CompanionHeaderPet(
                          key: _pet,
                          gaze: _gaze,
                          size: size,
                          bubbleAbove: resting,
                          bubbleBeside: !resting,
                          onOpenVoice: widget.onOpenVoice,
                          host: widget.host,
                          onBubbleHeight: (h) {
                            _sayHeight = h;
                            _room();
                          },
                          onTalking: (v) {
                            if (mounted) setState(() => _talking = v);
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
        final away = resting && !widget.onShell;
        return Offstage(
          offstage: away,
          child: TickerMode(enabled: !away, child: stack),
        );
      },
    );
  }
}

/// Reports its child's height, and 0 once gone.
class _Measured extends SingleChildRenderObjectWidget {
  const new({required this.onHeight, required super.child});

  final ValueChanged<double> onHeight;

  @override
  _RenderMeasured createRenderObject(BuildContext context) =>
      _RenderMeasured(onHeight);

  @override
  void updateRenderObject(BuildContext context, _RenderMeasured box) =>
      box.onHeight = onHeight;

  @override
  void didUnmountRenderObject(_RenderMeasured box) {
    final gone = box.onHeight;
    scheduleMicrotask(() => gone(0));
  }
}

class _RenderMeasured extends RenderProxyBox {
  new(this.onHeight);

  ValueChanged<double> onHeight;
  double? _told;

  @override
  void performLayout() {
    super.performLayout();
    final height = size.height;
    if (height == _told) return;
    _told = height;
    SchedulerBinding.instance.addPostFrameCallback((_) => onHeight(height));
  }
}

/// Fades and slides [child] aside while a list is being read down, and lets
/// the touches through to the page. Never for TalkBack, which finds a button
/// by its place.
class _AsideWhileReading extends StatelessWidget {
  const new({required this.reading, required this.offset, required this.child});

  final ValueListenable<bool>? reading;
  final Offset offset;
  final Widget child;

  static const ValueListenable<bool> _never = AlwaysStoppedAnimation<bool>(
    false,
  );

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final duration = media.disableAnimations
        ? Duration.zero
        : ZadDuration.quick;
    return ValueListenableBuilder<bool>(
      valueListenable: reading ?? _never,
      child: child,
      builder: (_, value, child) {
        final away = value && !media.accessibleNavigation;
        return IgnorePointer(
          ignoring: away,
          child: AnimatedSlide(
            offset: away ? offset : Offset.zero,
            duration: duration,
            curve: ZadCurves.standard,
            child: AnimatedOpacity(
              opacity: away ? 0.4 : 1,
              duration: duration,
              curve: ZadCurves.standard,
              child: child,
            ),
          ),
        );
      },
    );
  }
}

/// The small bubble beside the pet; a tap opens the care sheet.
class _HeaderBubble extends StatelessWidget {
  const new({
    required this.text,
    required this.rtl,
    required this.compact,
    required this.maxWidth,
    required this.onTap,
  });

  static const double width = 230;
  static const double besideWidth = 260;
  static const double minWidth = 96;

  /// Smaller type and padding, for the one beside the floating pet.
  final bool compact;
  final double maxWidth;

  final String text;
  final bool rtl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.85, end: 1),
      duration: still ? Duration.zero : ZadDuration.enter,
      curve: ZadCurves.springy,
      builder: (_, s, child) => Transform.scale(
        scale: s,
        alignment: compact
            ? (rtl ? Alignment.bottomLeft : Alignment.bottomRight)
            : (rtl ? Alignment.topLeft : Alignment.topRight),
        child: child,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Material(
          color: ZadColors.surface,
          elevation: 3,
          shadowColor: ZadColors.shadowSpot,
          borderRadius: BorderRadius.circular(ZadRadii.card),
          child: InkWell(
            key: const ValueKey<String>('pet-header-bubble'),
            borderRadius: BorderRadius.circular(ZadRadii.card),
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? ZadSpacing.sm : ZadSpacing.md,
                vertical: compact ? ZadSpacing.xs : ZadSpacing.sm,
              ),
              child: Text(
                text,
                style: (compact ? ZadType.labelMedium : ZadType.bodyMedium)
                    .copyWith(
                      fontWeight: FontWeight.w600,
                      color: ZadColors.ink,
                    ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── the care sheet ───────────────────────────────────────────────────────────

/// Opens the pet's care sheet: it talks, and three needs with their
/// buttons — food, water, and a pat on the pet itself.
Future<void> showCompanionCareSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: ZadColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(ZadRadii.sheet),
        ),
      ),
      builder: (_) => const CompanionCareSheet(),
    );

/// The care sheet's content.
class CompanionCareSheet extends ConsumerStatefulWidget {
  /// Creates it.
  const new({super.key});

  @override
  ConsumerState<CompanionCareSheet> createState() => _CompanionCareSheetState();
}

class _CompanionCareSheetState extends ConsumerState<CompanionCareSheet> {
  String? _line;
  CompanionState? _reaction;
  Timer? _reactionEnd;
  int _glow = 0;
  int _blink = 0;
  final List<_Float> _floats = <_Float>[];
  final List<Timer> _floatTimers = <Timer>[];
  int _floatSeq = 0;

  @override
  void dispose() {
    _reactionEnd?.cancel();
    for (final t in _floatTimers) {
      t.cancel();
    }
    super.dispose();
  }

  void _react(
    CompanionState mood,
    String line,
    ZadAnimKind kind,
    PetSound sound,
  ) {
    playPetSound(sound);
    setState(() {
      _line = line;
      _reaction = mood;
      _glow++;
      _blink++;
    });
    _reactionEnd?.cancel();
    _reactionEnd = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _reaction = null);
    });
    if (MediaQuery.disableAnimationsOf(context)) return;
    final added = <_Float>[];
    for (var i = 0; i < 3; i++) {
      final id = ++_floatSeq;
      added.add(_Float(id, kind, (i - 1) * 34.0, i * 90));
      late final Timer t;
      t = Timer(Duration(milliseconds: 1100 + i * 90), () {
        _floatTimers.remove(t);
        if (mounted) setState(() => _floats.removeWhere((f) => f.id == id));
      });
      _floatTimers.add(t);
    }
    setState(() => _floats.addAll(added));
  }

  void _feed() {
    final notifier = ref.read(petCareProvider.notifier);
    final outcome = notifier.feed();
    if (outcome == PetCareOutcome.done) {
      unawaited(HapticFeedback.mediumImpact());
      _react(
        CompanionState.celebrating,
        PetLines.fed(context.l10n, outcome),
        ZadAnimKind.apple,
        PetSound.munch,
      );
    } else {
      _react(
        CompanionState.happy,
        PetLines.fed(context.l10n, outcome),
        ZadAnimKind.heart,
        PetSound.cuteSqueak,
      );
    }
  }

  void _water() {
    final outcome = ref.read(petCareProvider.notifier).water();
    if (outcome == PetCareOutcome.done) {
      unawaited(HapticFeedback.mediumImpact());
      _react(
        CompanionState.celebrating,
        PetLines.watered(context.l10n, outcome),
        ZadAnimKind.water,
        PetSound.gulp,
      );
    } else {
      _react(
        CompanionState.happy,
        PetLines.watered(context.l10n, outcome),
        ZadAnimKind.sparkle,
        PetSound.cuteSqueak,
      );
    }
  }

  void _pat() {
    ref.read(petCareProvider.notifier).pet();
    unawaited(HapticFeedback.lightImpact());
    _react(
      CompanionState.happy,
      PetLines.petted(context.l10n),
      ZadAnimKind.heart,
      PetSound.purr,
    );
  }

  @override
  Widget build(BuildContext context) {
    final care = ref.watch(petCareProvider);
    if (care == null) return const SizedBox.shrink();
    final now = ref.watch(petClockProvider)();
    final mood = petMood(ref, care, now);
    final name = _petName(context, ref);
    final logged = ref.watch(companionProvider).value?.missions.logged ?? true;
    final line = _line ??= PetLines.forMood(
      context.l10n,
      mood,
      name: name,
      loggedToday: logged,
    );
    return SafeArea(
      top: false,
      // Scrolls on a short screen: the sheet grew a play button.
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          ZadSpacing.xl,
          ZadSpacing.md,
          ZadSpacing.xl,
          ZadSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: ZadColors.outline,
                  borderRadius: BorderRadius.circular(ZadRadii.pill),
                ),
              ),
            ),
            const SizedBox(height: ZadSpacing.lg),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    name,
                    style: ZadType.titleLarge.copyWith(
                      fontWeight: FontWeight.w800,
                      color: ZadColors.ink,
                    ),
                  ),
                ),
                if (care.careStreak > 0)
                  Row(
                    key: const ValueKey<String>('pet-care-streak'),
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const ZadAnimIcon(ZadAnimKind.fire, size: 18),
                      const SizedBox(width: ZadSpacing.xs),
                      Text(
                        context.l10n.petCareStreak(care.careStreak),
                        style: ZadType.labelLarge.copyWith(
                          color: ZadColors.mustardOchre,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: ZadSpacing.md),
            _SheetBubble(text: line),
            SizedBox(
              height: 150,
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: <Widget>[
                  Semantics(
                    button: true,
                    label: context.l10n.compPet(name),
                    child: CompanionOrb(
                      key: const ValueKey<String>('pet-care-orb'),
                      state: _reaction ?? mood,
                      size: 150,
                      glowTrigger: _glow,
                      blinkTrigger: _blink,
                      onTap: _pat,
                    ),
                  ),
                  for (final f in _floats)
                    IgnorePointer(
                      key: ValueKey<int>(f.id),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween<double>(begin: 0, end: 1),
                        duration: Duration(milliseconds: 1000 + f.delayMs),
                        curve: ZadCurves.standard,
                        builder: (_, t, child) {
                          final p =
                              ((t * (1000 + f.delayMs) - f.delayMs) / 1000)
                                  .clamp(0.0, 1.0);
                          return Opacity(
                            opacity: (1 - p) * (p > 0 ? 1 : 0),
                            child: Transform.translate(
                              offset: Offset(f.dx, -20 - 70 * p),
                              child: Transform.scale(
                                scale: 0.8 + 0.5 * p,
                                child: child,
                              ),
                            ),
                          );
                        },
                        child: ZadAnimIcon(f.kind, size: 30),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: ZadSpacing.md),
            _Meter(
              kind: ZadAnimKind.apple,
              label: context.l10n.petMeterFood,
              value: care.fullness(now),
              color: CompanionState.hungry.deep,
            ),
            const SizedBox(height: ZadSpacing.sm),
            _Meter(
              kind: ZadAnimKind.water,
              label: context.l10n.petMeterWater,
              value: care.hydration(now),
              color: CompanionState.thirsty.deep,
            ),
            const SizedBox(height: ZadSpacing.sm),
            _Meter(
              kind: ZadAnimKind.heart,
              label: context.l10n.petMeterJoy,
              value: care.joy(now),
              color: ZadColors.forestEmerald,
            ),
            const SizedBox(height: ZadSpacing.xs),
            Text(
              context.l10n.petPatHint(name),
              textAlign: TextAlign.center,
              style: ZadType.labelSmall.copyWith(color: ZadColors.textTertiary),
            ),
            const SizedBox(height: ZadSpacing.xl),
            Row(
              children: <Widget>[
                Expanded(
                  child: FilledButton(
                    key: const ValueKey<String>('pet-feed'),
                    onPressed: _feed,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      backgroundColor: CompanionState.hungry.deep,
                    ),
                    child: _IconLabel(ZadAnimKind.apple, context.l10n.petFeed),
                  ),
                ),
                const SizedBox(width: ZadSpacing.md),
                Expanded(
                  child: FilledButton(
                    key: const ValueKey<String>('pet-water'),
                    onPressed: _water,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      backgroundColor: CompanionState.thirsty.deep,
                    ),
                    child: _IconLabel(ZadAnimKind.water, context.l10n.petWater),
                  ),
                ),
              ],
            ),
            const SizedBox(height: ZadSpacing.sm),
            OutlinedButton(
              key: const ValueKey<String>('pet-play'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: () async {
                final l = context.l10n;
                final score = await showPetBallGame(context, name: name);
                if (!mounted || score == null) return;
                _react(
                  CompanionState.celebrating,
                  l.petPlayedLine(score),
                  ZadAnimKind.star,
                  PetSound.purr,
                );
              },
              child: Text(context.l10n.petPlayButton),
            ),
            const SizedBox(height: ZadSpacing.sm),
            OutlinedButton.icon(
              key: const ValueKey<String>('pet-games'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: () => ZadScreens.showGamesHub(context),
              icon: const Icon(Icons.sports_esports_outlined),
              label: Text(context.l10n.gamesHubButton),
            ),
            TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: () {
                final nav = Navigator.of(context);
                final host = nav.context;
                nav.pop();
                unawaited(ZadScreens.showCompanionStudio(host));
              },
              child: _IconLabel(ZadAnimKind.sparkle, context.l10n.petStudio),
            ),
          ],
        ),
      ),
    );
  }
}

@immutable
class _Float {
  const new(this.id, this.kind, this.dx, this.delayMs);

  final int id;
  final ZadAnimKind kind;
  final double dx;
  final int delayMs;
}

/// The bubble over the pet in the sheet, its tail pointing down at it.
class _SheetBubble extends StatelessWidget {
  const new({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Column(
    children: <Widget>[
      AnimatedSwitcher(
        duration: ZadDuration.quick,
        transitionBuilder: (child, a) => ScaleTransition(
          scale: Tween<double>(
            begin: 0.9,
            end: 1,
          ).animate(CurvedAnimation(parent: a, curve: ZadCurves.springy)),
          child: FadeTransition(opacity: a, child: child),
        ),
        child: Container(
          key: ValueKey<String>(text),
          padding: const EdgeInsets.symmetric(
            horizontal: ZadSpacing.lg,
            vertical: ZadSpacing.md,
          ),
          decoration: BoxDecoration(
            color: ZadColors.mint50,
            borderRadius: BorderRadius.circular(ZadRadii.cardLarge),
          ),
          child: Text(
            text,
            key: const ValueKey<String>('pet-line'),
            textAlign: TextAlign.center,
            style: ZadType.titleSmall.copyWith(
              fontWeight: FontWeight.w700,
              color: ZadColors.ink,
            ),
          ),
        ),
      ),
      const CustomPaint(
        size: Size(18, 9),
        painter: _TailPainter(ZadColors.mint50),
      ),
    ],
  );
}

class _TailPainter extends CustomPainter {
  const new(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close(),
    Paint()..color = color,
  );

  @override
  bool shouldRepaint(_TailPainter old) => old.color != color;
}

/// One need: its emoji, its name, a bar that fills as it is met.
class _Meter extends StatelessWidget {
  const new({
    required this.kind,
    required this.label,
    required this.value,
    required this.color,
  });

  final ZadAnimKind kind;
  final String label;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final low = value < PetCare.needBelow;
    final bar = low ? ZadColors.terracottaRust : color;
    return Semantics(
      label: '$label ${(value * 100).round()}%',
      excludeSemantics: true,
      child: Row(
        children: <Widget>[
          SizedBox(width: 28, child: ZadAnimIcon(kind, size: 22)),
          SizedBox(
            width: 64,
            child: Text(
              label,
              style: ZadType.labelLarge.copyWith(color: ZadColors.slate),
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(ZadRadii.pill),
              child: Container(
                height: 10,
                color: bar.withValues(alpha: 0.12),
                alignment: AlignmentDirectional.centerStart,
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: value),
                  duration: ZadDuration.settle,
                  curve: ZadCurves.standard,
                  builder: (_, v, _) => FractionallySizedBox(
                    widthFactor: v.clamp(0.0, 1.0),
                    heightFactor: 1,
                    child: ColoredBox(color: bar),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: ZadSpacing.sm),
          SizedBox(
            width: 40,
            child: Text(
              '${(value * 100).round()}%',
              textAlign: TextAlign.end,
              style: ZadType.labelMedium.copyWith(
                color: low ? ZadColors.terracottaRust : ZadColors.slate,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A picture then a word, for a button label.
class _IconLabel extends StatelessWidget {
  const new(this.kind, this.text);

  final ZadAnimKind kind;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    mainAxisAlignment: MainAxisAlignment.center,
    children: <Widget>[
      ZadAnimIcon(kind, size: 20),
      const SizedBox(width: ZadSpacing.xs),
      Flexible(child: Text(text)),
    ],
  );
}
