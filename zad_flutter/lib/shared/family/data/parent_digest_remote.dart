/// Reads the parent's weekly reports. Nothing is written from the app.
library;

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/shared/family/domain/parent_digest.dart';

/// How many rows one read asks for.
// Rows across all children (about 12 weeks each for up to 5 children).
const int kParentDigestLimit = 60;

/// The signed-in parent's reports.
abstract interface class ParentDigestRemote {
  /// The newest reports first. The policy `parent_reads_own_digests` returns
  /// only the signed-in parent's own rows.
  Future<List<ParentDigest>> fetchRecent();
}

/// The real table.
class SupabaseParentDigestRemote implements ParentDigestRemote {
  /// Creates a remote over a Supabase client.
  const new(this._client);

  final SupabaseClient _client;

  static const String _columns =
      'child_user_id, child_alias, week_start, total_spent, tx_count, '
      'top_category, delta_vs_prev_pct, daily_limit_exceeded, summary_text';

  @override
  Future<List<ParentDigest>> fetchRecent() async {
    final rows = await _client
        .from('zad_parent_digests')
        .select(_columns)
        .order('week_start', ascending: false)
        .limit(kParentDigestLimit);
    return <ParentDigest>[
      for (final row in rows.cast<Map<String, dynamic>>())
        ParentDigest.fromRow(row),
    ];
  }
}
