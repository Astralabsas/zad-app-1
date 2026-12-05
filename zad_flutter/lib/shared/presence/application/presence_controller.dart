/// Checks where this phone is while the app is open: the home Wi-Fi first,
/// then a foreground location against the home the phone learned for itself.
/// Coordinates stay on the phone. In the background the phone only notices
/// that no Wi-Fi is left (`zad_geofence`).
library;

import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/nearby/data/location_source.dart';
import 'package:zad/shared/places/application/place_engine.dart';
import 'package:zad/shared/places/domain/places.dart';
import 'package:zad/shared/presence/data/presence_remote.dart';
import 'package:zad/shared/presence/domain/presence.dart';
import 'package:zad_geofence/zad_geofence.dart';

/// The phone's Wi-Fi.
abstract interface class PresenceHost {
  /// Whether there is Wi-Fi, and which access point when allowed.
  Future<({bool wifi, String? bssid})> wifi();

  /// The rough background check, on or off.
  Future<void> watch({required bool on});
}

/// The real one, over zad_geofence.
class PluginPresenceHost implements PresenceHost {
  /// Creates it.
  const new([this._plugin = const ZadGeofence()]);

  final ZadGeofence _plugin;

  @override
  Future<({bool wifi, String? bssid})> wifi() => _plugin.homeWifi();

  @override
  Future<void> watch({required bool on}) => _plugin.watchWifi(on: on);
}

/// Null off a phone (and in tests): nothing is checked.
final presenceHostProvider = Provider<PresenceHost?>((ref) => null);

/// The card's data.
final FutureProvider<PresenceView> presenceViewProvider =
    FutureProvider.autoDispose<PresenceView>(
      (ref) => ref.watch(presenceRemoteProvider).view(),
      retry: (_, _) => null,
    );

/// One check. Failures leave the stored state as it was.
Future<void> checkPresence(Ref ref) async {
  final host = ref.read(presenceHostProvider);
  if (host == null) return;
  try {
    final remote = ref.read(presenceRemoteProvider);
    final view = await remote.view();
    if (!view.eligible || !view.share) {
      await host.watch(on: false);
      return;
    }
    final link = await host.wifi();
    final saved = view.wifi;
    final bssid = link.bssid;
    final onHomeWifi =
        saved != null &&
        bssid != null &&
        wifiHash(saved.salt, bssid) == saved.hash;
    final next = decidePresence(
      view: view,
      hasWifi: link.wifi,
      onHomeWifi: onHomeWifi,
      metresFromHome: onHomeWifi ? null : await _metresFromHome(ref),
      homeRadius: kHomeRadius,
      now: ref.read(nowProvider)().toUtc(),
    );
    if (next != null) await remote.set(next.state, next.source);
    final state = next?.state ?? view.state;
    final source = next?.source ?? view.source;
    await host.watch(on: state == Whereabouts.home && source == 'wifi');
    if (next != null) ref.invalidate(presenceViewProvider);
  } on Object catch (e) {
    debugPrint('presence check failed: $e');
  }
}

/// A foreground fix against the learned home; never asks for permission.
Future<double?> _metresFromHome(Ref ref) async {
  final raw = await ref.read(placeHostProvider)?.readState();
  if (raw == null) return null;
  final home = placeStateFromBlob(raw).home;
  if (home == null) return null;
  final location = ref.read(locationSourceProvider);
  if (await location.access() != LocationAccess.granted) return null;
  final fix = await location.current();
  return fix == null ? null : home.metresTo(fix.at);
}

/// Checks on open, on resume and when the network changes, for as long as
/// the signed-in adult's app watches it.
final Provider<void> presenceWatcherProvider = Provider<void>((ref) {
  if (ref.watch(presenceHostProvider) == null) return;
  void check() {
    // Foreground only: Android gives no access point name behind the app.
    final life = WidgetsBinding.instance.lifecycleState;
    if (life != null && life != AppLifecycleState.resumed) return;
    unawaited(checkPresence(ref));
  }

  final lifecycle = AppLifecycleListener(onResume: check);
  final network = Connectivity().onConnectivityChanged.listen((_) => check());
  ref.onDispose(() {
    lifecycle.dispose();
    unawaited(network.cancel());
  });
  scheduleMicrotask(check);
});
