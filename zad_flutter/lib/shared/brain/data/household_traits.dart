/// What describes the customer's home (`zad_household_traits`, E26a).
///
/// Read straight from the table (RLS: own rows only); written only through the
/// one door, `trait.set` and `trait.end`, which decides what is allowed.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:zad/core/data/commit_my_intent.dart';
import 'package:zad/core/data/providers.dart';

/// The traits the app asks about; the values are the server's names.
const List<String> homeTraitOptions = <String>[
  'newlywed',
  'student_abroad',
  'single_parent',
  'alone',
];

/// The account's own traits.
abstract interface class HouseholdTraitsRepository {
  /// The traits open now on the account's own member row.
  Future<Set<String>> open();

  /// Opens (`true`) or closes (`false`) each trait in [changes].
  Future<void> save(Map<String, bool> changes);
}

/// The real implementation.
class SupabaseHouseholdTraitsRepository implements HouseholdTraitsRepository {
  /// Creates a repository over a Supabase client.
  const new(this._client);

  final SupabaseClient _client;

  Future<String?> _selfMember() async {
    final row = await _client
        .from('zad_household_members')
        .select('id')
        .eq('kind', 'self')
        .maybeSingle();
    return row?['id'] as String?;
  }

  @override
  Future<Set<String>> open() async {
    final member = await _selfMember();
    if (member == null) return <String>{};
    final rows = await _client
        .from('zad_household_traits')
        .select('trait')
        .eq('member_id', member)
        .isFilter('ends_on', null);
    return <String>{for (final r in rows) r['trait'] as String};
  }

  @override
  Future<void> save(Map<String, bool> changes) async {
    final member = await _selfMember();
    if (member == null) throw StateError('no self member');
    for (final MapEntry(key: trait, value: on) in changes.entries) {
      try {
        await commitMyIntent(
          _client,
          kind: on ? 'trait.set' : 'trait.end',
          clientEventId: const Uuid().v4(),
          payload: <String, dynamic>{
            'member_id': member,
            'trait': trait,
            if (on) 'source': 'said',
          },
        );
      } on Object catch (error) {
        // One refusal (already open, say) must not stop the others.
        debugPrint('trait $trait not saved: $error');
      }
    }
  }
}

/// The repository; tests override it with a fake.
final householdTraitsRepositoryProvider = Provider<HouseholdTraitsRepository>(
  (ref) => SupabaseHouseholdTraitsRepository(ref.watch(supabaseClientProvider)),
);
