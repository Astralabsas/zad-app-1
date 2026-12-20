/// Barge-in: the customer speaks while زاد is speaking, and زاد stops.
///
/// Three guards keep زاد's own voice from setting it off: the recorder asks
/// the OS for echo cancellation, the customer's level must clear a floor AND
/// beat زاد's own playback level by a margin, and it must stay there for
/// several samples in a row. The thresholds are a first calibration made
/// without a phone: tune them on a real device before the switch goes on.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/env/zad_env.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';

/// What the detector saw in one sample.
enum BargeInStep {
  /// Nothing yet.
  none,

  /// The customer started talking over زاد.
  interrupted,

  /// The customer talked, then went quiet: the utterance is over.
  finished,
}

/// Decides, from mic and playback levels (both 0..1, ~8 samples a second),
/// whether the customer is talking over زاد, then when they stop.
class BargeInDetector {
  /// Creates a detector.
  new({
    this.floor = 0.5,
    this.margin = 0.2,
    this.needed = 3,
    this.grace = 5,
    this.quietLevel = 0.4,
    this.quietNeeded = 10,
  });

  /// The mic must be at least this loud, whatever زاد is doing.
  final double floor;

  /// ...and louder than زاد's own playback level by this much.
  final double margin;

  /// Consecutive loud samples before it counts.
  final int needed;

  /// Samples ignored after زاد starts, while the echo canceller settles.
  final int grace;

  /// Below this, a sample is quiet.
  final double quietLevel;

  /// Quiet samples in a row that end the utterance.
  final int quietNeeded;

  int _seen = 0;
  int _loud = 0;
  int _quiet = 0;
  bool _interrupted = false;

  /// Starts over for a new stretch of زاد speaking.
  void reset() {
    _seen = 0;
    _loud = 0;
    _quiet = 0;
    _interrupted = false;
  }

  /// One sample.
  BargeInStep feed({required double mic, required double own}) {
    if (_interrupted) {
      _quiet = mic < quietLevel ? _quiet + 1 : 0;
      return _quiet >= quietNeeded ? BargeInStep.finished : BargeInStep.none;
    }
    if (++_seen <= grace) return BargeInStep.none;
    _loud = (mic >= floor && mic >= own + margin) ? _loud + 1 : 0;
    if (_loud < needed) return BargeInStep.none;
    _interrupted = true;
    return BargeInStep.interrupted;
  }
}

/// The build's switch, apart so a test can turn it on.
final bargeInSwitchProvider = Provider<bool>((_) => ZadEnv.bargeIn);

/// Whether the voice sheet may listen while زاد speaks: the switch
/// (`--dart-define=ZAD_BARGE_IN=true`, off by default) and never for a child
/// account or kids mode.
final bargeInEnabledProvider = Provider<bool>(
  (ref) =>
      ref.watch(bargeInSwitchProvider) &&
      !ref.watch(isChildRoleProvider) &&
      !ref.watch(kidsModeActiveProvider),
);

/// True while the microphone is open only to hear an interruption. The voice
/// output normally stops the moment the mic records; not for this one.
final bargeInMonitoringProvider = NotifierProvider<BargeInMonitoring, bool>(
  BargeInMonitoring.new,
);

/// The flag behind [bargeInMonitoringProvider].
class BargeInMonitoring extends Notifier<bool> {
  @override
  bool build() => false;

  /// Whether it is on.
  bool get on => state;

  /// Turns it off if the container is still alive (a late microtask).
  void clear() {
    if (ref.mounted) state = false;
  }

  /// Sets it.
  set on(bool value) => state = value;
}
