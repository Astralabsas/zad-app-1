/// Google Play in-app updates, so a phone never stays on a dead version.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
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
class AppUpdater with WidgetsBindingObserver {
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
      if (info.updateAvailability ==
              UpdateAvailability.developerTriggeredUpdateInProgress ||
          (available &&
              info.updatePriority >= urgentPriority &&
              info.immediateUpdateAllowed)) {
        await play.immediate();
      } else if (available && info.flexibleUpdateAllowed) {
        if (await play.startFlexible() == AppUpdateResult.success) {
          WidgetsBinding.instance.addObserver(this);
        }
      }
    } on Object catch (e) {
      // Sideloaded builds and phones without Play.
      debugPrint('[update] skipped: $e');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The install restarts the app, so it waits until nobody is looking.
    if (state != AppLifecycleState.paused) return;
    WidgetsBinding.instance.removeObserver(this);
    // Not awaited by anyone: the plugin never answers a successful install.
    unawaited(
      _play!.completeFlexible().catchError((Object e) {
        debugPrint('[update] install failed: $e');
      }),
    );
  }

  /// Stops listening.
  void dispose() => WidgetsBinding.instance.removeObserver(this);
}

/// Bound on a released Android app only (bootstrap); null everywhere else.
final playUpdatesProvider = Provider<PlayUpdates?>((ref) => null);

/// The one instance; checked by the app shell after the first frame.
final appUpdaterProvider = Provider<AppUpdater>((ref) {
  final updater = AppUpdater(ref.watch(playUpdatesProvider));
  ref.onDispose(updater.dispose);
  return updater;
});
