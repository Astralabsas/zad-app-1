/// The four-tab layout's switch (plan 5.2a). On by default; a customer who
/// prefers the old layout turns it off in settings, and
/// `--dart-define=ZAD_OLD_NAV=true` ships a whole build with the old one.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';

/// `--dart-define=ZAD_OLD_NAV=true` builds with the old layout.
const bool zadOldNavBuild = bool.fromEnvironment('ZAD_OLD_NAV');

/// True when the four-tab layout is on. Kept in the `device` box like the
/// other on-phone preferences, so a sign-out does not clear it.
class NewNavController extends Notifier<bool> {
  static const String _key = 'new_nav_enabled';

  @override
  bool build() {
    if (zadOldNavBuild) return false;
    try {
      return ref.read(localStoreProvider).device.get(_key) != 'false';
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
