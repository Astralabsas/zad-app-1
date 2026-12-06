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
  String name,
  String description,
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
    name: 'الخطوة الأولى',
    description: 'أضف سعرك الأول',
    icon: '🌟',
    lottieAsset: 'assets/lottie/badges/badge_first_step.json',
    points: 10,
    condition: AchievementCondition.contributionCount,
    threshold: 1,
  ),
  (
    id: 'rising_star',
    name: 'نجم صاعد',
    description: 'أضف 10 أسعار',
    icon: '⭐',
    lottieAsset: 'assets/lottie/badges/badge_rising_star.json',
    points: 50,
    condition: AchievementCondition.contributionCount,
    threshold: 10,
  ),
  (
    id: 'market_analyst',
    name: 'محلل أسواق',
    description: 'أضف 50 سعر',
    icon: '📊',
    lottieAsset: 'assets/lottie/badges/badge_market_analyst.json',
    points: 200,
    condition: AchievementCondition.contributionCount,
    threshold: 50,
  ),
  (
    id: 'expert_reporter',
    name: 'خبير التقارير',
    description: 'أضف 100 سعر',
    icon: '🏆',
    lottieAsset: 'assets/lottie/badges/badge_expert_reporter.json',
    points: 500,
    condition: AchievementCondition.contributionCount,
    threshold: 100,
  ),
  (
    id: 'on_fire',
    name: 'أسبوع متتالي',
    description: 'ساهم 7 أيام متتالية',
    icon: '🔥',
    lottieAsset: 'assets/lottie/badges/badge_on_fire.json',
    points: 100,
    condition: AchievementCondition.streak,
    threshold: 7,
  ),
  (
    id: 'consistency',
    name: 'الصبر والمثابرة',
    description: 'مجموع 500 نقطة',
    icon: '💪',
    lottieAsset: 'assets/lottie/badges/badge_consistency.json',
    points: 150,
    condition: AchievementCondition.totalScore,
    threshold: 500,
  ),
  (
    id: 'first_transaction',
    name: 'أول معاملة',
    description: 'سجّل أول معاملة ليك',
    icon: '🌟',
    lottieAsset: 'assets/lottie/badges/badge_first_transaction.json',
    points: 10,
    condition: AchievementCondition.serverGranted,
    threshold: 0,
  ),
  (
    id: 'first_receipt',
    name: 'أول فاتورة',
    description: 'صوّر أول فاتورة',
    icon: '📊',
    lottieAsset: 'assets/lottie/badges/badge_first_receipt.json',
    points: 20,
    condition: AchievementCondition.serverGranted,
    threshold: 0,
  ),
  (
    id: 'streak_7',
    name: 'سلسلة ٧ أيام',
    description: 'حافظ على سلسلتك ٧ أيام',
    icon: '🔥',
    lottieAsset: 'assets/lottie/badges/badge_streak_7.json',
    points: 100,
    condition: AchievementCondition.serverGranted,
    threshold: 0,
  ),
  (
    id: 'tasbih_tree',
    name: 'شجرة التسبيح',
    description: 'كمّل أول شجرة تسبيح ٩٩ ضغطة',
    icon: '🏆',
    lottieAsset: 'assets/lottie/badges/badge_tasbih_tree.json',
    points: 30,
    condition: AchievementCondition.serverGranted,
    threshold: 0,
  ),
  (
    id: 'saved_1000',
    name: 'ألف متوفرة',
    description: 'وفّر ١٠٠٠ في هدف',
    icon: '💪',
    lottieAsset: 'assets/lottie/badges/badge_saved_1000.json',
    points: 100,
    condition: AchievementCondition.serverGranted,
    threshold: 0,
  ),
  (
    id: 'zado_run_300',
    name: 'زادو ران',
    description: 'اجمع ٣٠٠ في زادو ران',
    icon: '⭐',
    lottieAsset: 'assets/lottie/badges/badge_zado_run_300.json',
    points: 50,
    condition: AchievementCondition.serverGranted,
    threshold: 0,
  ),
];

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
  String? nextName,
  String? nextProgress,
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

  final progress = next == null
      ? null
      : switch (next.condition) {
          AchievementCondition.contributionCount =>
            '$contributions/${next.threshold} مساهمة',
          AchievementCondition.streak =>
            '$streak/${next.threshold} أيام متتالية',
          AchievementCondition.totalScore => '$total/${next.threshold} نقطة',
          AchievementCondition.serverGranted => '',
        };

  return (
    (
      level: total ~/ 100 + 1,
      totalPoints: total,
      contributions: contributions,
      streak: streak,
      unlocked: ids.length,
      nextName: next?.name,
      nextProgress: progress,
    ),
    <AchievementView>[
      for (final d in kAchievementCatalog)
        (def: d, unlocked: ids.contains(d.id), at: unlockedAt[d.id]),
    ],
  );
}
