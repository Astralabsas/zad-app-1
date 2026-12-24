/// «البسيط» (plan 5.13): a home of big icons and voice first, for whoever
/// picks it. Kept in the `device` box like the other on-phone preferences.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/family/application/family_controller.dart';

/// The two homes. An older version also kept «الذكي»; a phone that saved it
/// reads as [current].
enum HomeMode {
  /// «النهارده», the whole home.
  current,

  /// Big icons, the top four actions, voice first.
  simple,
}

/// Picks up to [limit] sections ordered by descending [screenOpens] count,
/// breaking ties by the original order in [sections].
List<T> topSectionsByOpens<T>(
  List<T> sections,
  String Function(T) idOf,
  Map<String, int> screenOpens, {
  int limit = 4,
}) {
  if (sections.isEmpty || limit <= 0) return <T>[];
  final indexed = <(int, T)>[
    for (var i = 0; i < sections.length; i++) (i, sections[i]),
  ]..sort((a, b) {
      final ca = math.max(0, screenOpens[idOf(a.$2)] ?? 0);
      final cb = math.max(0, screenOpens[idOf(b.$2)] ?? 0);
      final byOpens = cb.compareTo(ca);
      return byOpens != 0 ? byOpens : a.$1.compareTo(b.$1);
    });
  return <T>[for (final entry in indexed.take(limit)) entry.$2];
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
    try {
      unawaited(ref.read(localStoreProvider).device.put(_modeKey, mode.name));
    } on Object {
      // No store (a test): the choice lives this run only.
    }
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
    try {
      unawaited(
        ref.read(localStoreProvider).device.put(_suggestedKey, 'true'),
      );
    } on Object {
      // No store (a test): the flag lives this run only.
    }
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
