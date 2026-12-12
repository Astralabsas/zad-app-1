/// 5-second SSV fallback client (`ad_reward_fallback` in `zad-brain`).
///
/// When AdMob's `onUserEarnedReward` fires, SSV usually lands within a couple of
/// seconds. If SSV is still absent after 5 seconds, the client calls this safe
/// server endpoint once per ad watch; the server acquires a per-user advisory
/// lock and checks both today's grant count and the 60-second gap so the
/// reward is never granted twice.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/edge_client.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/quota/domain/ad_kind.dart';

/// Server fallback behind an interface for tests.
abstract interface class AdRewardFallbackRemote {
  /// Grants the reward once if SSV has not yet incremented today's count past
  /// [expectedAdsToday]. True when the reward is now confirmed in the balance
  /// (either newly granted by the fallback or already granted by SSV).
  Future<bool> grantIfDelayed({AdKind? kind, required int expectedAdsToday});
}

/// Calls `zad-brain` (`ad_reward_fallback`). Uses a lazy client getter so tests
/// that do not initialize Supabase fail soft cleanly.
class SupabaseAdRewardFallbackRemote implements AdRewardFallbackRemote {
  /// Creates it.
  const new(this._client);

  final SupabaseClient Function() _client;

  @override
  Future<bool> grantIfDelayed({
    AdKind? kind,
    required int expectedAdsToday,
  }) async {
    try {
      final response = await invokeEdge(
        _client(),
        'zad-brain',
        body: <String, dynamic>{
          'action': 'ad_reward_fallback',
          if (kind != null) 'kind': kind.name,
          'expected_ads_today': expectedAdsToday,
        },
      );
      final data = response.data;
      if (data is Map) {
        return data['granted'] == true || data['already_granted'] == true;
      }
      return false;
    } on Object catch (e) {
      debugPrint('[ads] ssv fallback failed: $e');
      return false;
    }
  }
}

/// The fallback remote in use.
final adRewardFallbackRemoteProvider = Provider<AdRewardFallbackRemote>(
  (ref) =>
      SupabaseAdRewardFallbackRemote(() => ref.read(supabaseClientProvider)),
);
