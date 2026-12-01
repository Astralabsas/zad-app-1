/// Reads the member's own morning digest. Nothing is written from the app.
library;

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/shared/family/domain/morning_digest.dart';

/// The signed-in member's digest.
abstract interface class MorningDigestRemote {
  /// The newest row that has a text, or null. The policy
  /// `user_reads_own_family_digest` returns only the signed-in user's rows.
  Future<MorningDigest?> fetchLatest();
}

/// The real table.
class SupabaseMorningDigestRemote implements MorningDigestRemote {
  /// Creates a remote over a Supabase client.
  const new(this._client);

  final SupabaseClient _client;

  @override
  Future<MorningDigest?> fetchLatest() async {
    final rows = await _client
        .from('zad_family_digest_log')
        .select('digest_date, body')
        .not('body', 'is', null)
        .order('digest_date', ascending: false)
        .limit(1);
    final list = rows.cast<Map<String, dynamic>>();
    return list.isEmpty ? null : MorningDigest.fromRow(list.first);
  }
}
