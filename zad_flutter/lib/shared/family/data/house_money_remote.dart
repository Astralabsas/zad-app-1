/// Who may pay for an errand from the house's money
/// (`zad_family_responsibilities`, the `house_money` domain). The server
/// decides who may add or stop whom; `zad_responsibility_set` is the one write.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/data/sync/sync_failure.dart';

/// One adult who holds it, and who gave it to them.
typedef HouseMoneyHolder = ({String userId, String? grantedBy});

/// The read and the write.
abstract interface class HouseMoneyRemote {
  /// The adults who hold it in [familyId]; throws when the read fails.
  Future<List<HouseMoneyHolder>> holders(String familyId);

  /// Gives it to [userId] or stops it; throws when the server refuses.
  Future<void> set(String userId, {required bool on});
}

/// Over Supabase.
class SupabaseHouseMoneyRemote implements HouseMoneyRemote {
  /// Creates the remote.
  const new(this._client);

  final SupabaseClient _client;

  @override
  Future<List<HouseMoneyHolder>> holders(String familyId) async {
    final now = DateTime.now().toUtc().toIso8601String();
    final rows = await _client
        .from('zad_family_responsibilities')
        .select('user_id, granted_by')
        .eq('family_id', familyId)
        .eq('domain', 'house_money')
        .filter('subject_user', 'is', null)
        .filter('revoked_at', 'is', null)
        .or('ends_at.is.null,ends_at.gt.$now');
    return <HouseMoneyHolder>[
      for (final r in rows)
        (userId: r['user_id'] as String, grantedBy: r['granted_by'] as String?),
    ];
  }

  @override
  Future<void> set(String userId, {required bool on}) async {
    final answer = await _client.rpc<dynamic>(
      'zad_responsibility_set',
      params: <String, dynamic>{
        'p_user': userId,
        'p_domain': 'house_money',
        'p_on': on,
      },
    );
    if (answer is! Map || answer['ok'] != true) {
      throw ServerRefusal(
        'zad_responsibility_set',
        '${answer is Map ? answer['reason'] : 'unknown'}',
      );
    }
  }
}

/// The remote, replaceable in tests.
final Provider<HouseMoneyRemote> houseMoneyRemoteProvider =
    Provider<HouseMoneyRemote>(
      (ref) => SupabaseHouseMoneyRemote(ref.watch(supabaseClientProvider)),
    );
