/// Who lives with the customer (`zad_household_members`, v2 1.2).
///
/// Read straight from the table (RLS: own rows only); written only through the
/// one door, `household.person_added` / `household.person_removed`, which
/// decides what is allowed and turns an age into a birth year.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:zad/core/data/commit_my_intent.dart';
import 'package:zad/core/data/providers.dart';

/// The relations the door accepts; the values are the server's names.
const List<String> householdRelations = <String>[
  'spouse',
  'son',
  'daughter',
  'father',
  'mother',
  'brother',
  'sister',
  'grandfather',
  'grandmother',
  'other',
];

/// One person of the home, other than the account itself.
class HouseholdPerson {
  /// Creates a person.
  const new({
    required this.id,
    required this.name,
    this.relation,
    this.birthYear,
    this.fromFamily = false,
  });

  /// `zad_household_members.id`.
  final String id;

  /// Their name.
  final String name;

  /// One of [householdRelations]; null for a linked family account.
  final String? relation;

  /// Their birth year, when known.
  final int? birthYear;

  /// Kept by the family link; changed from the family screen, not here.
  final bool fromFamily;
}

/// Reads and writes the home's people.
abstract interface class HouseholdPeopleRepository {
  /// The people, or null when this account may not manage them (a minor).
  Future<List<HouseholdPerson>?> list();

  /// Adds a person the customer has just confirmed.
  Future<void> add({
    required String name,
    required String relation,
    required int age,
  });

  /// Removes a person the customer added.
  Future<void> remove(String id);
}

/// The real implementation.
class SupabaseHouseholdPeopleRepository implements HouseholdPeopleRepository {
  /// Creates a repository over a Supabase client.
  const new(this._client);

  final SupabaseClient _client;

  @override
  Future<List<HouseholdPerson>?> list() async {
    if (await _client.rpc<dynamic>('zad_i_am_minor') != false) return null;
    final rows = await _client
        .from('zad_household_members')
        .select(
          'id, display_name, relation, birth_year, '
          'synced_from_family, family_member_id',
        )
        .neq('kind', 'self')
        .isFilter('archived_at', null)
        .order('created_at');
    return <HouseholdPerson>[
      for (final r in rows)
        HouseholdPerson(
          id: r['id'] as String,
          name: r['display_name'] as String,
          relation: r['relation'] as String?,
          birthYear: r['birth_year'] as int?,
          fromFamily:
              r['synced_from_family'] == true || r['family_member_id'] != null,
        ),
    ];
  }

  @override
  Future<void> add({
    required String name,
    required String relation,
    required int age,
  }) => commitMyIntent(
    _client,
    kind: 'household.person_added',
    clientEventId: const Uuid().v4(),
    payload: <String, dynamic>{'name': name, 'relation': relation, 'age': age},
  );

  @override
  Future<void> remove(String id) => commitMyIntent(
    _client,
    kind: 'household.person_removed',
    clientEventId: const Uuid().v4(),
    payload: <String, dynamic>{'member_id': id},
  );
}

/// The repository; tests override it with a fake.
final householdPeopleRepositoryProvider = Provider<HouseholdPeopleRepository>(
  (ref) => SupabaseHouseholdPeopleRepository(ref.watch(supabaseClientProvider)),
);

/// The people on screen. Null hides the card: a minor, or the read failed.
final FutureProvider<List<HouseholdPerson>?> householdPeopleProvider =
    FutureProvider.autoDispose<List<HouseholdPerson>?>((ref) async {
      try {
        return await ref.watch(householdPeopleRepositoryProvider).list();
      } on Object catch (error) {
        debugPrint('household people read failed: $error');
        return null;
      }
    });
