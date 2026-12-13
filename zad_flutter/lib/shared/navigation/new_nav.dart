/// The four-tab layout's switch (plan 5.2a). Off by default: the shell the
/// customer knows is untouched until it is turned on, per person in
/// settings or for a whole build with `--dart-define=ZAD_NEW_NAV=true`.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';

/// `--dart-define=ZAD_NEW_NAV=true` turns the layout on for a cloud build.
const bool zadNewNavBuild = bool.fromEnvironment('ZAD_NEW_NAV');

/// True when the four-tab layout is on. Kept in the `device` box like the
/// other on-phone preferences, so a sign-out does not clear it.
class NewNavController extends Notifier<bool> {
  static const String _key = 'new_nav_enabled';

  @override
  bool build() {
    if (zadNewNavBuild) return true;
    try {
      return ref.read(localStoreProvider).device.get(_key) == 'true';
    } on Object {
      return false;
    }
  }

  /// Turns it on or off; the screen follows at once, the write after.
  void set({required bool enabled}) {
    if (state == enabled) return;
    state = enabled;
    unawaited(
      ref.read(localStoreProvider).device.put(_key, enabled ? 'true' : 'false'),
    );
  }
}

/// Whether the four-tab layout is on.
final newNavEnabledProvider = NotifierProvider<NewNavController, bool>(
  NewNavController.new,
);
