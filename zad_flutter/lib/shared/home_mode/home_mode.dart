/// «شكل زاد» (plan 5.13): how Home looks, chosen by the customer. The
/// current home stays the default; nothing changes until a mode is picked.
/// Kept in the `device` box like the other on-phone preferences.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/family/application/family_controller.dart';

/// The three looks.
enum HomeMode {
  /// Today's home, unchanged.
  current,

  /// The same cards, reordered by what matters now.
  smart,

  /// Big icons, the top four actions, voice first.
  simple,
}

/// Age from which «البسيط» is suggested once.
const int kHomeModeSuggestFromAge = 60;

const String _modeKey = 'home_mode';
const String _suggestedKey = 'home_mode_suggested';

/// The chosen look; [HomeMode.current] until one is picked.
class HomeModeController extends Notifier<HomeMode> {
  @override
  HomeMode build() {
    try {
      final v = ref.read(localStoreProvider).device.get(_modeKey);
      return HomeMode.values.asNameMap()[v] ?? HomeMode.current;
    } on Object {
      return HomeMode.current;
    }
  }

  /// Picks a look; the screen follows at once, the write after.
  void set(HomeMode mode) {
    if (state == mode) return;
    state = mode;
    unawaited(ref.read(localStoreProvider).device.put(_modeKey, mode.name));
  }
}

/// The chosen look.
final homeModeProvider = NotifierProvider<HomeModeController, HomeMode>(
  HomeModeController.new,
);

/// Whether the one-time suggestion was answered.
class HomeModeSuggested extends Notifier<bool> {
  @override
  bool build() {
    try {
      return ref.read(localStoreProvider).device.get(_suggestedKey) == 'true';
    } on Object {
      return false;
    }
  }

  /// Never shows the suggestion again.
  void done() {
    if (state) return;
    state = true;
    unawaited(ref.read(localStoreProvider).device.put(_suggestedKey, 'true'));
  }
}

/// The suggestion's flag.
final homeModeSuggestedProvider = NotifierProvider<HomeModeSuggested, bool>(
  HomeModeSuggested.new,
);

/// True when home should offer «البسيط»: the member is
/// [kHomeModeSuggestFromAge] or older by `birth_year`, still on the
/// current look, and not asked before.
final homeModeSuggestProvider = Provider<bool>((ref) {
  if (ref.watch(homeModeSuggestedProvider)) return false;
  if (ref.watch(homeModeProvider) != HomeMode.current) return false;
  final view = ref.watch(familyControllerProvider);
  final year = view.family?.me(view.userId)?.birthYear;
  if (year == null) return false;
  final age = ref.watch(nowProvider)().year - year;
  return age >= kHomeModeSuggestFromAge && age <= 120;
});
