/// «شكل زاد» (plan 5.13): how Home looks, chosen by the customer. The
/// current home stays the default; nothing changes until a mode is picked.
/// Kept in the `device` box like the other on-phone preferences.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/brain/domain/home_signals.dart';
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

/// The four reorderable block groups on `HomeScreen`.
enum HomeBlockGroup {
  /// Alerts, proposals, critical shortages/meds, offline/quiet banners, rescue.
  urgent,

  /// Balance card, daily safe spend, coverage note.
  money,

  /// Daily brief, today's items, family strip, stock, recent transactions,
  /// close day.
  today,

  /// «عوالمك» sections grid.
  worlds,
}

const Set<String> _moneyScreens = <String>{
  'budget',
  'statement',
  'subscriptions',
  'debts',
  'obligations',
  'savings',
  'camera_receipt',
};

const Set<String> _todayScreens = <String>{
  'inventory',
  'shopping',
  'pharmacy',
  'appointments',
  'recipes',
  'tasks',
  'family',
  'family_chat',
  'places',
  'tasbiha',
  'glucose',
  'prayer',
};

const Set<String> _worldsScreens = <String>{
  'prices',
  'offers',
  'games',
  'achievements',
  'companion',
  'maintenance',
  'documents',
  'insights',
  'nearby',
};

const List<HomeBlockGroup> _smartFallbackOrder = <HomeBlockGroup>[
  HomeBlockGroup.urgent,
  HomeBlockGroup.today,
  HomeBlockGroup.money,
  HomeBlockGroup.worlds,
];

int _opensScore(Set<String> keys, Map<String, int> opens) {
  var total = 0;
  for (final k in keys) {
    total += math.max(0, opens[k] ?? 0);
  }
  return total;
}

/// Ranks the four home block groups for [HomeMode.smart] using [signals],
/// [screenOpens], [budgetThreat], and [hasCriticalItems].
///
/// Urgent blocks are placed first whenever an urgent condition is active;
/// otherwise groups are ordered by recent usage and signals with a
/// deterministic fallback.
List<HomeBlockGroup> rankSmartHomeGroups({
  HomeSignals? signals,
  Map<String, int> screenOpens = const <String, int>{},
  String? budgetThreat,
  bool hasCriticalItems = false,
}) {
  final threat = signals?.threat ?? budgetThreat;
  final moneyThreat = threat == 'DANGER' || threat == 'OVER';
  final medsLow = signals != null && signals.medicinesLow.isNotEmpty;
  final urgentActive = moneyThreat || medsLow || hasCriticalItems;

  final moneyScore =
      _opensScore(_moneyScreens, screenOpens) +
      (moneyThreat ? 10 : (threat == 'WATCH' ? 4 : 0)) +
      (signals?.dailyLeft != null && signals!.dailyLeft! <= 0 ? 4 : 0);

  final todayScore =
      _opensScore(_todayScreens, screenOpens) +
      (medsLow ? 6 : 0) +
      (hasCriticalItems ? 6 : 0) +
      (signals?.seasonAhead != null || signals?.seasonNow != null ? 3 : 0);

  final worldsScore = _opensScore(_worldsScreens, screenOpens);

  if (!urgentActive && moneyScore == 0 && todayScore == 0 && worldsScore == 0) {
    return _smartFallbackOrder;
  }

  final scores = <HomeBlockGroup, int>{
    HomeBlockGroup.money: moneyScore,
    HomeBlockGroup.today: todayScore,
    HomeBlockGroup.worlds: worldsScore,
  };

  const nonUrgentTieOrder = <HomeBlockGroup>[
    HomeBlockGroup.today,
    HomeBlockGroup.money,
    HomeBlockGroup.worlds,
  ];
  final rankedNonUrgent = List<HomeBlockGroup>.of(nonUrgentTieOrder)
    ..sort((a, b) {
      final byScore = (scores[b] ?? 0).compareTo(scores[a] ?? 0);
      if (byScore != 0) return byScore;
      return nonUrgentTieOrder.indexOf(a).compareTo(
        nonUrgentTieOrder.indexOf(b),
      );
    });

  return urgentActive
      ? <HomeBlockGroup>[HomeBlockGroup.urgent, ...rankedNonUrgent]
      : <HomeBlockGroup>[...rankedNonUrgent, HomeBlockGroup.urgent];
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
