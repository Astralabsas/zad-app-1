/// 2.2: two people in the household that may be one (`zad_person_merge_open`),
/// and the admin's answer (`zad_person_merge_resolve`). The server checks the
/// caller is the household's admin; merging is not undone automatically.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/providers.dart';

/// One open "same person?" suggestion, with both names.
@immutable
class PersonMergeSuggestion {
  /// Creates one.
  const new({required this.id, required this.nameA, required this.nameB});

  /// Reads one entry of `zad_person_merge_open`.
  factory fromJson(Map<String, dynamic> j) => PersonMergeSuggestion(
    id: j['id'] as String,
    nameA: j['name_a'] as String? ?? '',
    nameB: j['name_b'] as String? ?? '',
  );

  /// The suggestion's id.
  final String id;

  /// The first person's name.
  final String nameA;

  /// The second person's name.
  final String nameB;
}

/// Lists and resolves suggestions.
abstract interface class PersonMergeRemote {
  /// Open suggestions; empty for anyone but the household's admin.
  Future<List<PersonMergeSuggestion>> open();

  /// Merges (`accept`) or keeps apart. Throws when the server refuses.
  Future<void> resolve(String id, {required bool accept});
}

/// The real functions.
class SupabasePersonMergeRemote implements PersonMergeRemote {
  /// Creates a remote over a Supabase client.
  const new(this._client);

  final SupabaseClient _client;

  @override
  Future<List<PersonMergeSuggestion>> open() async {
    final raw = await _client.rpc<dynamic>('zad_person_merge_open');
    return <PersonMergeSuggestion>[
      for (final e in raw as List<dynamic>? ?? const <dynamic>[])
        PersonMergeSuggestion.fromJson(Map<String, dynamic>.from(e as Map)),
    ];
  }

  @override
  Future<void> resolve(String id, {required bool accept}) async {
    await _client.rpc<dynamic>(
      'zad_person_merge_resolve',
      params: <String, dynamic>{'p_suggestion_id': id, 'p_accept': accept},
    );
  }
}

/// The remote, replaceable in tests.
final Provider<PersonMergeRemote> personMergeRemoteProvider =
    Provider<PersonMergeRemote>(
      (ref) => SupabasePersonMergeRemote(ref.watch(supabaseClientProvider)),
    );

/// Open suggestions, read each time the family screen opens. No retry.
final FutureProvider<List<PersonMergeSuggestion>> personMergeOpenProvider =
    FutureProvider.autoDispose<List<PersonMergeSuggestion>>(
      (ref) => ref
          .watch(personMergeRemoteProvider)
          .open()
          .timeout(kScreenReadTimeout),
      retry: (_, _) => null,
    );
