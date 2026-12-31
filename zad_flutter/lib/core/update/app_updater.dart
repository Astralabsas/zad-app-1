/// Google Play in-app updates, so a phone never stays on a dead version.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_update/in_app_update.dart';

/// The calls Play answers.
abstract interface class PlayUpdates {
  /// What Play has for this install.
  Future<AppUpdateInfo> check();

  /// Play's full-screen update.
  Future<AppUpdateResult> immediate();

  /// Downloads in the background; answers once downloaded or refused.
  Future<AppUpdateResult> startFlexible();

  /// Installs what [startFlexible] downloaded.
  Future<void> completeFlexible();
}

/// [PlayUpdates] through the plugin.
class PluginPlayUpdates implements PlayUpdates {
  /// Creates it.
  const new();

  @override
  Future<AppUpdateInfo> check() => InAppUpdate.checkForUpdate();

  @override
  Future<AppUpdateResult> immediate() => InAppUpdate.performImmediateUpdate();

  @override
  Future<AppUpdateResult> startFlexible() => InAppUpdate.startFlexibleUpdate();

  @override
  Future<void> completeFlexible() => InAppUpdate.completeFlexibleUpdate();
}

/// Asks Play at start and after a long absence. Never throws.
class AppUpdater {
  /// Creates it; null [PlayUpdates] does nothing.
  new(this._play);

  /// From this release priority up, the update takes the whole screen.
  static const int urgentPriority = 4;

  /// Shortest absence after which a resume checks Play again.
  static const Duration minAbsence = Duration(minutes: 30);

  final PlayUpdates? _play;
  bool _checked = false;
  bool _checking = false;

  /// The first call checks; later ones do nothing.
  Future<void> check() async {
    if (_checked) return;
    _checked = true;
    await _run();
  }

  /// Checks again after [minAbsence] away.
  Future<void> onResume({required Duration away}) async {
    if (away < minAbsence) return;
    // 30 minutes away is not the camera or file picker, so restarting is safe.
    await _run();
  }

  Future<void> _run() async {
    final play = _play;
    if (play == null || _checking) return;
    _checking = true;
    try {
      final info = await play.check();
      final available =
          info.updateAvailability == UpdateAvailability.updateAvailable;
      if (info.installStatus == InstallStatus.downloaded) {
        // Installing restarts the app. Safe at start or after a long absence;
        // a brief background trip may be the camera or the file picker.
        await play.completeFlexible();
      } else if (info.updateAvailability ==
              UpdateAvailability.developerTriggeredUpdateInProgress ||
          (available &&
              info.updatePriority >= urgentPriority &&
              info.immediateUpdateAllowed)) {
        await play.immediate();
      } else if (available && info.flexibleUpdateAllowed) {
        await play.startFlexible();
      }
    } on Object catch (e) {
      // Sideloaded builds and phones without Play.
      debugPrint('[update] skipped: $e');
    } finally {
      _checking = false;
    }
  }
}

/// Bound on a released Android app only (bootstrap); null everywhere else.
final playUpdatesProvider = Provider<PlayUpdates?>((ref) => null);

/// The one instance; checked by the app shell after the first frame.
final appUpdaterProvider = Provider<AppUpdater>(
  (ref) => AppUpdater(ref.watch(playUpdatesProvider)),
);
