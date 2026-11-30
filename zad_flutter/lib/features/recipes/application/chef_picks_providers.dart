/// What «اختيارات الشيف» reads: today's trending items, the family size, and
/// the picks over the chef's last answer.
///
/// Both outside reads are fail-soft garnish: a missing RPC, no session or an
/// empty profile read as nothing, never an error on the chef screen. Nothing
/// here asks a model anything.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:zad/core/data/providers.dart';
import 'package:zad/features/recipes/application/recipes_controller.dart';
import 'package:zad/features/recipes/domain/chef_picks.dart';
import 'package:zad/shared/brain/data/memory_repository.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/worlds/application/world_views.dart';

/// Items households are buying a lot of today (`zad_chef_trend_items`, fed by
/// `zad-trend-surge`). Empty on any failure.
final FutureProvider<List<String>> chefTrendItemsProvider =
    FutureProvider.autoDispose<List<String>>((ref) async {
      try {
        final raw = await ref
            .watch(worldViewsRepositoryProvider)
            .fetch(
              'zad_chef_trend_items',
              params: <String, dynamic>{'p_limit': 8},
            );
        if (raw is! List) return const <String>[];
        return <String>[
          for (final row in raw)
            if (row is Map)
              if ((row['item_key'] as Object?)?.toString().trim() ?? ''
                  case final k when k.isNotEmpty)
                k,
        ];
      } on Object {
        return const <String>[];
      }
    });

/// The household size the customer told زاد, from the profile already on the
/// phone; null when unknown.
final Provider<int?> chefFamilySizeProvider = Provider<int?>((ref) {
  try {
    final n = ref
        .watch(memoryRepositoryProvider)
        .cached()
        .profile
        ?.householdSize;
    return n != null && n > 0 ? n : null;
  } on Object {
    return null;
  }
});

/// The picks over the last answer, best reason first. Empty before the first
/// ask.
final Provider<List<ChefPick>> chefPicksProvider = Provider<List<ChefPick>>((
  ref,
) {
  final view = ref.watch(recipesControllerProvider);
  final suggestions = view.suggestions;
  if (suggestions == null) return const <ChefPick>[];
  final pantry = ref.watch(pantryControllerProvider.select((v) => v.items));
  final trends = ref.watch(chefTrendItemsProvider).value ?? const <String>[];
  return chefPicks(
    recipes: suggestions.recipes,
    pantry: pantry,
    today: _civilToday(ref),
    trends: trends,
    ratings: view.ratings,
  );
});

// The account's civil day, not the device's; a screen opened without the
// account store (a test) falls back to the UTC day.
DateTime _civilToday(Ref ref) {
  final now = ref.read(nowProvider)().toUtc();
  try {
    final zone = tz.getLocation(ref.watch(accountTimeZoneProvider));
    final local = tz.TZDateTime.from(now, zone);
    return DateTime.utc(local.year, local.month, local.day);
  } on Object {
    return DateTime.utc(now.year, now.month, now.day);
  }
}
