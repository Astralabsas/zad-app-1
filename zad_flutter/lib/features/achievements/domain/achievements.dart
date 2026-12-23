/// Kotlin's achievements logic (`AchievementsScreen.kt`): the fixed catalogue
/// from `zad-market-intelligence/gamification.ts`, and progress from the
/// user's crowdsourced `price_index` rows.
///
/// An achievement is unlocked when a `user_achievements` row says so **or**
/// when the measured progress reaches it. The rows were written by
/// zad-market-intelligence, which was removed on 2026-09-05; since then
/// nothing writes them, so «مقفول» stayed on every badge whatever the
/// customer contributed (found 2026-10-01: 0 rows ever).
library;

import 'package:zad/core/l10n/l10n.dart';

/// What unlocks an achievement.
enum AchievementCondition {
  /// Prices contributed.
  contributionCount,

  /// Consecutive days.
  streak,

  /// Points earned.
  totalScore,

  /// Granted only by the server (`zad_grant_achievement`); progress on the
  /// phone never unlocks it, only its `user_achievements` row does.
  serverGranted,
}

/// One catalogue entry. `lottieAsset` is the badge's animation, drawn by
/// `tool/make_badge_lottie.py`; `icon` is what shows if it cannot load.
typedef AchievementDef = ({
  String id,
  String icon,
  String lottieAsset,
  int points,
  AchievementCondition condition,
  int threshold,
});

/// The same catalogue as `gamification.ts`'s `ACHIEVEMENTS`.
const List<AchievementDef> kAchievementCatalog = <AchievementDef>[
  (
    id: 'first_step',
    icon: '🌟',
    lottieAsset: 'assets/lottie/badges/badge_first_step.json',
    points: 10,
    condition: AchievementCondition.contributionCount,
    threshold: 1,
  ),
  (
    id: 'rising_star',
    icon: '⭐',
    lottieAsset: 'assets/lottie/badges/badge_rising_star.json',
    points: 50,
    condition: AchievementCondition.contributionCount,
    threshold: 10,
  ),
  (
    id: 'market_analyst',
    icon: '📊',
    lottieAsset: 'assets/lottie/badges/badge_market_analyst.json',
    points: 200,
    condition: AchievementCondition.contributionCount,
    threshold: 50,
  ),
  (
    id: 'expert_reporter',
    icon: '🏆',
    lottieAsset: 'assets/lottie/badges/badge_expert_reporter.json',
    points: 500,
    condition: AchievementCondition.contributionCount,
    threshold: 100,
  ),
  (
    id: 'on_fire',
    icon: '🔥',
    lottieAsset: 'assets/lottie/badges/badge_on_fire.json',
    points: 100,
    condition: AchievementCondition.streak,
    threshold: 7,
  ),
  (
    id: 'consistency',
    icon: '💪',
    lottieAsset: 'assets/lottie/badges/badge_consistency.json',
    points: 150,
    condition: AchievementCondition.totalScore,
    threshold: 500,
  ),
  (
    id: 'first_transaction',
    icon: '🌟',
    lottieAsset: 'assets/lottie/badges/badge_first_transaction.json',
    points: 10,
    condition: AchievementCondition.serverGranted,
    threshold: 0,
  ),
  (
    id: 'first_receipt',
    icon: '📊',
    lottieAsset: 'assets/lottie/badges/badge_first_receipt.json',
    points: 20,
    condition: AchievementCondition.serverGranted,
    threshold: 0,
  ),
  (
    id: 'streak_7',
    icon: '🔥',
    lottieAsset: 'assets/lottie/badges/badge_streak_7.json',
    points: 100,
    condition: AchievementCondition.serverGranted,
    threshold: 0,
  ),
  (
    id: 'tasbih_tree',
    icon: '🏆',
    lottieAsset: 'assets/lottie/badges/badge_tasbih_tree.json',
    points: 30,
    condition: AchievementCondition.serverGranted,
    threshold: 0,
  ),
  (
    id: 'saved_1000',
    icon: '💪',
    lottieAsset: 'assets/lottie/badges/badge_saved_1000.json',
    points: 100,
    condition: AchievementCondition.serverGranted,
    threshold: 0,
  ),
  (
    id: 'zado_run_300',
    icon: '⭐',
    lottieAsset: 'assets/lottie/badges/badge_zado_run_300.json',
    points: 50,
    condition: AchievementCondition.serverGranted,
    threshold: 0,
  ),
];

/// The badge's name as the customer reads it.
String achievementName(String id, ZadL10n l) => switch (id) {
  'first_step' => l.achFirstStepName,
  'rising_star' => l.achRisingStarName,
  'market_analyst' => l.achMarketAnalystName,
  'expert_reporter' => l.achExpertReporterName,
  'on_fire' => l.achOnFireName,
  'consistency' => l.achConsistencyName,
  'first_transaction' => l.achFirstTransactionName,
  'first_receipt' => l.achFirstReceiptName,
  'streak_7' => l.achStreak7Name,
  'tasbih_tree' => l.achTasbihTreeName,
  'saved_1000' => l.achSaved1000Name,
  'zado_run_300' => l.achZadoRun300Name,
  _ => id,
};

/// What earns the badge.
String achievementDescription(String id, ZadL10n l) => switch (id) {
  'first_step' => l.achFirstStepDesc,
  'rising_star' => l.achRisingStarDesc,
  'market_analyst' => l.achMarketAnalystDesc,
  'expert_reporter' => l.achExpertReporterDesc,
  'on_fire' => l.achOnFireDesc,
  'consistency' => l.achConsistencyDesc,
  'first_transaction' => l.achFirstTransactionDesc,
  'first_receipt' => l.achFirstReceiptDesc,
  'streak_7' => l.achStreak7Desc,
  'tasbih_tree' => l.achTasbihTreeDesc,
  'saved_1000' => l.achSaved1000Desc,
  'zado_run_300' => l.achZadoRun300Desc,
  _ => '',
};

/// How far along the next badge is.
String achievementProgress(AchievementNext next, ZadL10n l) {
  final (:def, :done) = next;
  return switch (def.condition) {
    AchievementCondition.contributionCount => l.achProgressContributions(
      done,
      def.threshold,
    ),
    AchievementCondition.streak => l.achProgressStreak(done, def.threshold),
    AchievementCondition.totalScore => l.achProgressPoints(done, def.threshold),
    AchievementCondition.serverGranted => '',
  };
}

/// The closest badge still locked, and what counts towards it so far.
typedef AchievementNext = ({AchievementDef def, int done});

/// One real `user_achievements` row.
typedef UnlockedRow = ({String achievementId, int points});

/// One achievement as shown; `at` is when the server recorded it, when it
/// has (one earned by progress alone has no row yet).
typedef AchievementView = ({AchievementDef def, bool unlocked, DateTime? at});

/// The header figures.
typedef AchievementStats = ({
  int level,
  int totalPoints,
  int contributions,
  int streak,
  int unlocked,
  AchievementNext? next,
});

/// `calculateStreak` from `gamification.ts`, literally: 1 when the last
/// contribution is within a day, else 0 — its limitation, kept as is.
int contributionStreak(DateTime? last, DateTime now) {
  if (last == null) return 0;
  final days = (now.difference(last).inMilliseconds / 86400000).ceil();
  return days > 1 ? 0 : 1;
}

/// Kotlin's `buildAchievementsUiState`.
(AchievementStats, List<AchievementView>) buildAchievements({
  required List<UnlockedRow> unlocked,
  required int contributions,
  required int streak,
  Map<String, DateTime> unlockedAt = const <String, DateTime>{},
}) {
  final points = <String, int>{
    for (final r in unlocked) r.achievementId: r.points,
    for (final d in kAchievementCatalog) d.id: d.points,
  };
  final ids = {for (final r in unlocked) r.achievementId};
  var total = 0;

  bool met(AchievementDef d) => switch (d.condition) {
    AchievementCondition.contributionCount => contributions >= d.threshold,
    AchievementCondition.streak => streak >= d.threshold,
    AchievementCondition.totalScore => total >= d.threshold,
    AchievementCondition.serverGranted => false,
  };

  // Earned points can unlock a points badge, whose points can unlock the
  // next: settle until nothing changes.
  for (var changed = true; changed;) {
    total = ids.fold<int>(0, (sum, id) => sum + (points[id] ?? 0));
    final more = <String>{
      for (final d in kAchievementCatalog)
        if (!ids.contains(d.id) && met(d)) d.id,
    };
    changed = more.isNotEmpty;
    ids.addAll(more);
  }

  // Kotlin's minByOrNull: the first entry with the smallest threshold.
  AchievementDef? next;
  for (final d in kAchievementCatalog) {
    if (d.condition == AchievementCondition.serverGranted) continue;
    if (ids.contains(d.id) || met(d)) continue;
    if (next == null || d.threshold < next.threshold) next = d;
  }

  return (
    (
      level: total ~/ 100 + 1,
      totalPoints: total,
      contributions: contributions,
      streak: streak,
      unlocked: ids.length,
      next: next == null
          ? null
          : (
              def: next,
              done: switch (next.condition) {
                AchievementCondition.contributionCount => contributions,
                AchievementCondition.streak => streak,
                AchievementCondition.totalScore => total,
                AchievementCondition.serverGranted => 0,
              },
            ),
    ),
    <AchievementView>[
      for (final d in kAchievementCatalog)
        (def: d, unlocked: ids.contains(d.id), at: unlockedAt[d.id]),
    ],
  );
}
