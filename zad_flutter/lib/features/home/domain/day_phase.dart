/// The part of the day the home greets by, and how Zado stands in it.
library;

import 'package:zad/shared/orb/domain/companion_state.dart';

/// The part of the day the sky shows.
enum HomeDayPhase {
  /// 05:00 up to 08:00.
  dawn,

  /// 08:00 up to 12:00.
  morning,

  /// 12:00 up to 16:00.
  noon,

  /// 16:00 up to 19:00 — the sunset.
  evening,

  /// 19:00 up to 05:00.
  night;

  /// The companion's pose in this part of the day.
  CompanionState get pose => switch (this) {
    dawn || evening => CompanionState.idle,
    morning || noon => CompanionState.happy,
    night => CompanionState.sleepy,
  };
}

/// The phase of the day for a civil [hour] (0-23) in the account's zone.
HomeDayPhase homeDayPhaseOf(int hour) {
  if (hour >= 5 && hour < 8) return HomeDayPhase.dawn;
  if (hour >= 8 && hour < 12) return HomeDayPhase.morning;
  if (hour >= 12 && hour < 16) return HomeDayPhase.noon;
  if (hour >= 16 && hour < 19) return HomeDayPhase.evening;
  return HomeDayPhase.night;
}
