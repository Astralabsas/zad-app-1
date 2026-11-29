/// Whether the guided tour is due on this phone (once, after the first steps).
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/auth/application/session_controller.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';

/// The tour's state: true while it is armed and has not been shown yet.
///
/// Kept in the `device` box, like `intro_seen`: a sign-out does not bring the
/// tour back, and a phone shows it once. [arm] is called when the first steps
/// finish; the shell shows the tour on its next first build.
class TourController extends Notifier<bool> {
  static const String _seenKey = 'tour_seen';
  static const String _dueKey = 'tour_due';

  @override
  bool build() {
    final device = ref.read(localStoreProvider).device;
    return device.get(_dueKey) == 'true' && device.get(_seenKey) != 'true';
  }

  /// Arms the tour, unless it has been seen on this phone already.
  void arm() {
    final device = ref.read(localStoreProvider).device;
    if (state || device.get(_seenKey) == 'true') return;
    state = true;
    unawaited(device.put(_dueKey, 'true'));
  }

  /// Shown: it is never armed again on this phone.
  void markSeen() {
    final device = ref.read(localStoreProvider).device;
    state = false;
    unawaited(device.put(_seenKey, 'true'));
    unawaited(device.delete(_dueKey));
  }
}

/// The controller.
final tourControllerProvider = NotifierProvider<TourController, bool>(
  TourController.new,
);

/// Whether the tour should open now. Only for a signed-in account, never in
/// kids mode.
final tourDueProvider = Provider<bool>((ref) {
  if (ref.watch(sessionControllerProvider) == null) return false;
  if (ref.watch(kidsModeActiveProvider)) return false;
  return ref.watch(tourControllerProvider);
});
