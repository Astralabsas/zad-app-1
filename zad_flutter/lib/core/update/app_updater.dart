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

/// Asks Play once and acts on the answer. Never throws.
class AppUpdater {
  /// Creates it; null [PlayUpdates] does nothing.
  new(this._play);

  /// From this release priority up, the update takes the whole screen.
  static const int urgentPriority = 4;

  final PlayUpdates? _play;
  bool _checked = false;

  /// The first call checks; later ones do nothing.
  Future<void> check() async {
    final play = _play;
    if (play == null || _checked) return;
    _checked = true;
    try {
      final info = await play.check();
      final available =
          info.updateAvailability == UpdateAvailability.updateAvailable;
      if (info.installStatus == InstallStatus.downloaded) {
        // Installing restarts the app. At the next start nothing is open yet;
        // going to the background is not a safe moment, because the camera
        // and the file picker put the app there in the middle of a task.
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
    }
  }
}

/// Bound on a released Android app only (bootstrap); null everywhere else.
final playUpdatesProvider = Provider<PlayUpdates?>((ref) => null);

/// The one instance; checked by the app shell after the first frame.
final appUpdaterProvider = Provider<AppUpdater>(
  (ref) => AppUpdater(ref.watch(playUpdatesProvider)),
);
