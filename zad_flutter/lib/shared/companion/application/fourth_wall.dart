/// ZadFourthWall: the one engine for Zado breaking the fourth wall (E5).
///
/// He knows he is a character in an app: he comments on being poked, on you
/// going quiet, on you coming back, and he points at the right button. Every
/// line is built from something real on the phone (the tap count, the last
/// time he saw you, the account's clock) and none calls a model.
///
/// Rules, in one place so no screen has its own:
///   * at least `minGap` between any two lines, and at most `maxPerSession`;
///   * a line is never the same twice running for the same event;
///   * silent when the customer turned it off, in kids mode, or when the
///     phone asks for reduced motion;
///   * one voice at a time: while one speaker's line is up, no other speaks
///     ([ZadFourthWall.hold]);
///   * the paywall aside is a deliberate product moment: it is not held back
///     by the gap or the session cap, only by the off switch and kids mode.
///
/// Text lives in the `fourthWall*` ARB keys, three variants per event.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';

/// A pause this long ends a burst of taps.
const Duration tapBurstWindow = Duration(seconds: 4);

/// A burst this long gets a line instead of the care sheet.
const int tapBurstMin = 5;

/// Away less than this is just a moment; the two-day sleep
/// (`companion_moments.dart`) takes over from 48 hours.
const Duration awayMin = Duration(hours: 6);

/// Away this long or more is the sleep moment's, not an aside.
const Duration awayMax = Duration(hours: 48);

/// No game invite from this account-clock hour…
const int quietFromHour = 23;

/// …until this one: the server's default quiet hours.
const int quietUntilHour = 7;

/// What Zado can comment on.
enum FourthWallEvent {
  /// A burst of taps on the pet (`tapBurstMin` or more).
  repeatedPetTap,

  /// The customer has been quiet for a while.
  longIdle,

  /// Zado points at the button the customer is after.
  pointAtAction,

  /// The customer is back after being away.
  returnAfterAbsence,

  /// Back after 6 to 48 hours: says how long it was.
  awayHours,

  /// The small hours (0 to 4) and the early morning (4 to 7).
  clockHour,

  /// On the subscription screen; never pushes a price.
  paywall,

  /// The floating pet hid at the side of the screen and came back.
  peek,

  /// The customer dragged the floating pet somewhere else.
  petMoved,

  /// The customer has just logged a transaction on this phone.
  spendLogged,

  /// Zado asks the customer to come and play; never in the quiet hours.
  gameInvite,
}

/// Decides whether Zado speaks, and what he says.
class ZadFourthWall {
  /// An engine whose [allowed] says whether the customer wants it at all
  /// (setting on, not kids mode).
  new({
    required bool Function() allowed,
    DateTime Function()? clock,
    math.Random? random,
  }) : _allowed = allowed,
       _clock = clock ?? DateTime.now,
       _random = random ?? math.Random();

  /// Least time between two lines.
  static const Duration minGap = Duration(seconds: 90);

  /// Most lines in one session.
  static const int maxPerSession = 3;

  /// How long a line is up: no other speaker starts inside it.
  static const Duration lineTime = Duration(seconds: 6);

  Object? _holder;
  DateTime? _heldUntil;

  final bool Function() _allowed;
  final DateTime Function() _clock;
  final math.Random _random;

  DateTime? _lastAt;
  int _spoken = 0;
  final Map<FourthWallEvent, int> _lastVariant = <FourthWallEvent, int>{};

  /// Lines said so far this session.
  int get spoken => _spoken;

  /// [by] is speaking now (a line of this engine's or one of its own): the
  /// others wait [lineTime].
  void hold(Object by) {
    _holder = by;
    _heldUntil = _clock().add(lineTime);
  }

  /// Whether someone other than [by] is speaking now.
  bool takenFrom(Object? by) {
    final until = _heldUntil;
    return until != null && _holder != by && _clock().isBefore(until);
  }

  /// The line for [event], or null when it does not apply or is held back.
  ///
  /// [count] is the tap count (repeatedPetTap), [away] the time since the pet
  /// last saw the customer (awayHours), [hour] the account's clock 0 to 23
  /// (clockHour and gameInvite), [name] the pet's name (paywall), [speaker]
  /// who will say it (a speaker that also calls [hold]; the scene's Zado
  /// passes none).
  String? lineFor(
    FourthWallEvent event, {
    required ZadL10n l10n,
    String name = '',
    int count = 0,
    Duration? away,
    int? hour,
    bool reducedMotion = false,
    Object? speaker,
  }) {
    // Does it apply at all? Not applying never uses up the gap.
    final variants = _variants(event, l10n, name, count, away, hour);
    if (variants == null) return null;
    if (reducedMotion || !_allowed()) return null;

    final now = _clock();
    final paywall = event == FourthWallEvent.paywall;
    if (!paywall) {
      if (takenFrom(speaker)) return null;
      if (_spoken >= maxPerSession) return null;
      final last = _lastAt;
      if (last != null && now.difference(last) < minGap) return null;
    }

    var i = _random.nextInt(variants.length);
    final previous = _lastVariant[event];
    if (previous != null && i == previous) i = (i + 1) % variants.length;
    _lastVariant[event] = i;
    if (!paywall) {
      _lastAt = now;
      _spoken++;
      hold(speaker ?? this);
    }
    return variants[i];
  }

  List<String>? _variants(
    FourthWallEvent event,
    ZadL10n l,
    String name,
    int count,
    Duration? away,
    int? hour,
  ) {
    switch (event) {
      case FourthWallEvent.repeatedPetTap:
        if (count < tapBurstMin) return null;
        return <String>[
          l.fourthWallRepeatedPetTap1,
          l.fourthWallRepeatedPetTap2,
          l.fourthWallRepeatedPetTap3,
        ];
      case FourthWallEvent.longIdle:
        return <String>[
          l.fourthWallLongIdle1,
          l.fourthWallLongIdle2,
          l.fourthWallLongIdle3,
        ];
      case FourthWallEvent.pointAtAction:
        return <String>[
          l.fourthWallPointAtAction1,
          l.fourthWallPointAtAction2,
          l.fourthWallPointAtAction3,
        ];
      case FourthWallEvent.returnAfterAbsence:
        return <String>[
          l.fourthWallReturnAfterAbsence1,
          l.fourthWallReturnAfterAbsence2,
          l.fourthWallReturnAfterAbsence3,
        ];
      case FourthWallEvent.awayHours:
        if (away == null || away < awayMin || away >= awayMax) return null;
        final hours = away.inHours;
        return hours >= 24
            ? <String>[
                l.fourthWallAwayDay1,
                l.fourthWallAwayDay2,
                l.fourthWallAwayDay3,
              ]
            : <String>[
                l.fourthWallAwayHours1(hours),
                l.fourthWallAwayHours2(hours),
                l.fourthWallAwayHours3(hours),
              ];
      case FourthWallEvent.clockHour:
        if (hour == null) return null;
        if (hour >= 0 && hour < 4) {
          return <String>[
            l.fourthWallSmallHours1(hour),
            l.fourthWallSmallHours2(hour),
            l.fourthWallSmallHours3(hour),
          ];
        }
        if (hour >= 4 && hour < 7) {
          return <String>[
            l.fourthWallDawn1,
            l.fourthWallDawn2,
            l.fourthWallDawn3,
          ];
        }
        return null;
      case FourthWallEvent.peek:
        return <String>[
          l.fourthWallPeek1,
          l.fourthWallPeek2,
          l.fourthWallPeek3,
        ];
      case FourthWallEvent.petMoved:
        return <String>[
          l.fourthWallPetMoved1,
          l.fourthWallPetMoved2,
          l.fourthWallPetMoved3,
        ];
      case FourthWallEvent.spendLogged:
        return <String>[
          l.fourthWallSpendLogged1,
          l.fourthWallSpendLogged2,
          l.fourthWallSpendLogged3,
        ];
      case FourthWallEvent.gameInvite:
        if (hour == null || hour < quietUntilHour || hour >= quietFromHour) {
          return null;
        }
        return <String>[
          l.fourthWallGameInvite1,
          l.fourthWallGameInvite2,
          l.fourthWallGameInvite3,
        ];
      case FourthWallEvent.paywall:
        return <String>[
          l.fourthWallPaywall1(name),
          l.fourthWallPaywall2(name),
          l.fourthWallPaywall3(name),
        ];
    }
  }
}

/// True when the customer lets Zado break the fourth wall. Default on; kept
/// in the `device` box, which a sign-out does not clear.
class FourthWallEnabledController extends Notifier<bool> {
  static const String _key = 'fourth_wall_enabled';

  @override
  bool build() => ref.read(localStoreProvider).device.get(_key) != 'false';

  /// Turns it on or off; the screen follows at once, the write after.
  void set({required bool enabled}) {
    if (state == enabled) return;
    state = enabled;
    unawaited(
      ref.read(localStoreProvider).device.put(_key, enabled ? 'true' : 'false'),
    );
  }
}

/// The `fourthWallEnabled` setting.
final fourthWallEnabledProvider =
    NotifierProvider<FourthWallEnabledController, bool>(
      FourthWallEnabledController.new,
    );

/// The clock the engine reads; a test overrides it.
final fourthWallClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// The engine, one per app run, so "three a session" means a run.
final zadFourthWallProvider = Provider<ZadFourthWall>((ref) {
  return ZadFourthWall(
    allowed: () =>
        ref.read(fourthWallEnabledProvider) &&
        !ref.read(kidsModeActiveProvider),
    clock: ref.watch(fourthWallClockProvider),
  );
});
