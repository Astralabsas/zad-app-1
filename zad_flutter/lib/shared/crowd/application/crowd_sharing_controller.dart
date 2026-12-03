/// The crowd-sharing switch's state (E32).
///
/// The screen draws what the server said, never what the customer last
/// tapped: `sharing` is null until the server has answered, and it only
/// changes to the value the server stored. A failed write leaves it where it
/// was and returns false, so the screen can say so.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/shared/crowd/data/crowd_sharing_remote.dart';

/// What the switch draws.
@immutable
class CrowdSharingState {
  /// Creates a state.
  const new({this.sharing, this.saving = false});

  /// The server's value; null until it has answered.
  final bool? sharing;

  /// A write is in flight.
  final bool saving;
}

/// Loads the server's value and stores the customer's choice.
class CrowdSharingController extends Notifier<CrowdSharingState> {
  @override
  CrowdSharingState build() {
    unawaited(_load());
    return const CrowdSharingState();
  }

  Future<void> _load() async {
    try {
      final on = await ref.read(crowdSharingRemoteProvider).read();
      state = CrowdSharingState(sharing: on, saving: state.saving);
    } on Object catch (e) {
      debugPrint('[crowd] could not read sharing switch: $e');
    }
  }

  /// Stores [on]. Returns true only when the server kept exactly [on]. Not
  /// queued and not optimistic: on failure the state stays as it was.
  Future<bool> setSharing({required bool on}) async {
    if (state.saving || state.sharing == null) return false;
    state = CrowdSharingState(sharing: state.sharing, saving: true);
    try {
      final kept = await ref.read(crowdSharingRemoteProvider).write(on: on);
      state = CrowdSharingState(sharing: kept);
      return kept == on;
    } on Object catch (e) {
      debugPrint('[crowd] could not store sharing switch: $e');
      state = CrowdSharingState(sharing: state.sharing);
      return false;
    }
  }
}

/// The switch's state for the settings screen.
final crowdSharingControllerProvider =
    NotifierProvider<CrowdSharingController, CrowdSharingState>(
      CrowdSharingController.new,
    );
