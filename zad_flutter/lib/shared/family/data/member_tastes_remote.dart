/// E33 7.9: the foods a member likes and dislikes, as they said or entered
/// them. Who may see and write them is the server's rule (`zad_member_tastes`);
/// writes go through the one door.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/commit_my_intent.dart';
import 'package:zad/core/data/edge_client.dart';
import 'package:zad/core/data/providers.dart';

/// One liked or disliked food.
@immutable
class MemberTaste {
  /// Creates one.
  const new({
    required this.id,
    required this.item,
    required this.liked,
    this.canDelete = false,
  });

  /// Reads one `tastes` entry.
  factory fromJson(Map<String, dynamic> j) => MemberTaste(
    id: j['id'] as String,
    item: j['item'] as String,
    liked: j['liked'] == true,
    canDelete: j['can_delete'] == true,
  );

  /// The row.
  final String id;

  /// The food, in their words.
  final String item;

  /// Liked, or not to their taste.
  final bool liked;

  /// Whether this viewer may delete it.
  final bool canDelete;
}

/// What this viewer may see of one member's tastes.
@immutable
class MemberTastes {
  /// Creates one.
  const new({this.canAdd = false, this.tastes = const <MemberTaste>[]});

  /// Reads the `zad_member_tastes` answer.
  factory fromJson(Map<String, dynamic> j) => MemberTastes(
    canAdd: j['can_add'] == true,
    tastes: <MemberTaste>[
      for (final e in j['tastes'] as List<dynamic>? ?? const <dynamic>[])
        MemberTaste.fromJson(Map<String, dynamic>.from(e as Map)),
    ],
  );

  /// Whether this viewer may add and delete.
  final bool canAdd;

  /// Likes first.
  final List<MemberTaste> tastes;
}

/// Reads and writes tastes. `member` is a `family_members.id`, or null for the
/// account itself.
abstract interface class MemberTastesRemote {
  /// Null when this viewer may not see them.
  Future<MemberTastes?> fetch(String? member);

  /// Records one. Throws when not saved.
  Future<void> set(String? member, String item, {required bool liked});

  /// Removes one. Throws when not saved.
  Future<void> remove(String id);
}

/// The real function and door.
class SupabaseMemberTastesRemote implements MemberTastesRemote {
  /// Creates a remote over a Supabase client.
  const new(this._client);

  final SupabaseClient _client;

  @override
  Future<MemberTastes?> fetch(String? member) async {
    final raw = await _client.rpc<dynamic>(
      'zad_member_tastes',
      params: <String, dynamic>{'p_member': member},
    );
    final answer = Map<String, dynamic>.from(raw as Map);
    return answer['ok'] == true ? MemberTastes.fromJson(answer) : null;
  }

  @override
  Future<void> set(String? member, String item, {required bool liked}) =>
      commitMyIntent(
        _client,
        kind: 'trait.taste_set',
        clientEventId: 'taste:${newTraceId()}',
        payload: <String, dynamic>{
          'family_member_id': ?member,
          'item': item,
          'liked': liked,
        },
      );

  @override
  Future<void> remove(String id) => commitMyIntent(
    _client,
    kind: 'trait.taste_remove',
    clientEventId: 'taste-remove:${newTraceId()}',
    payload: <String, dynamic>{'taste_id': id},
  );
}

/// The remote, replaceable in tests.
final Provider<MemberTastesRemote> memberTastesRemoteProvider =
    Provider<MemberTastesRemote>(
      (ref) => SupabaseMemberTastesRemote(ref.watch(supabaseClientProvider)),
    );

/// One member's tastes, read each time the card opens. No automatic retry.
final FutureProviderFamily<MemberTastes?, String?> memberTastesProvider =
    FutureProvider.autoDispose.family<MemberTastes?, String?>(
      (ref, member) => ref
          .watch(memberTastesRemoteProvider)
          .fetch(member)
          .timeout(kScreenReadTimeout),
      retry: (_, _) => null,
    );
