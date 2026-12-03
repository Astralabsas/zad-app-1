/// Links between two homes (`zad_family_links`, E29). Reading is
/// `zad_home_links`; every write goes through the one door, which decides who
/// may invite, accept and unlink. Linking shares no data.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/commit_my_intent.dart';
import 'package:zad/core/data/edge_client.dart';
import 'package:zad/core/data/providers.dart';

/// One link, as this home may see it.
typedef HomeLink = ({String id, bool active, String? name, String? code});

/// This home's links, and whether this account may change them.
typedef HomeLinks = ({bool canManage, List<HomeLink> links});

/// `zad_home_links`' answer.
HomeLinks homeLinksFromJson(Object? json) {
  final map = Map<String, dynamic>.from(json! as Map);
  return (
    canManage: map['can_manage'] == true,
    links: <HomeLink>[
      for (final raw in map['links'] as List<dynamic>)
        (
          id: (raw as Map)['id'] as String,
          active: raw['status'] == 'active',
          name: raw['name'] as String?,
          code: raw['code'] as String?,
        ),
    ],
  );
}

/// Reads, invites, accepts and unlinks. A refusal throws `ServerRefusal`.
abstract interface class FamilyLinksRemote {
  /// The links of this account's home.
  Future<HomeLinks> load();

  /// Creates a one-time code for another home.
  Future<void> invite();

  /// Accepts another home's code.
  Future<void> accept(String code);

  /// Ends a link, or cancels a code still waiting.
  Future<void> revoke(String linkId);
}

/// Over Supabase.
class SupabaseFamilyLinksRemote implements FamilyLinksRemote {
  /// Creates the remote.
  const new(this._client);

  final SupabaseClient _client;

  @override
  Future<HomeLinks> load() async =>
      homeLinksFromJson(await _client.rpc<Object?>('zad_home_links'));

  @override
  Future<void> invite() =>
      _commit('family.link_invited', const <String, dynamic>{});

  @override
  Future<void> accept(String code) =>
      _commit('family.link_accepted', <String, dynamic>{'code': code});

  @override
  Future<void> revoke(String linkId) =>
      _commit('family.link_revoked', <String, dynamic>{'link_id': linkId});

  Future<void> _commit(String kind, Map<String, dynamic> payload) async {
    await commitMyIntent(
      _client,
      kind: kind,
      clientEventId: 'home_link:${newTraceId()}',
      payload: payload,
    );
  }
}

/// The remote.
final familyLinksRemoteProvider = Provider<FamilyLinksRemote>(
  (ref) => SupabaseFamilyLinksRemote(ref.watch(supabaseClientProvider)),
);

/// This home's links; refetched with `ref.invalidate` after any change.
final FutureProvider<HomeLinks> familyLinksProvider =
    FutureProvider.autoDispose<HomeLinks>(
      (ref) => ref.watch(familyLinksRemoteProvider).load(),
    );
