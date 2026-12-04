/// Links between two homes (`zad_family_links`, E29). Reading is
/// `zad_home_links`; invite, accept and unlink go through the one door, which
/// decides who may. Linking alone shares no data; a medicine owner may then
/// open their own medicines to one named adult of the other home.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/commit_my_intent.dart';
import 'package:zad/core/data/edge_client.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/data/sync/sync_failure.dart';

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

/// An adult of the other home the medicine owner may pick.
typedef LinkPerson = ({String userId, String? name, bool shared});

/// A medicine another home's adult opened to this account. No stock, no price.
typedef SharedMedicine = ({
  String name,
  String? dosage,
  String? times,
  String? forPerson,
});

/// `zad_home_link_meds`' answer: whom to pick per link, and what was shared.
typedef LinkMedicines = ({
  Map<String, List<LinkPerson>> people,
  List<({String? owner, List<SharedMedicine> medicines})> sharedWithMe,
});

/// `zad_home_link_meds`' answer.
LinkMedicines linkMedicinesFromJson(Object? json) {
  final map = Map<String, dynamic>.from(json! as Map);
  return (
    people: <String, List<LinkPerson>>{
      for (final raw in map['links'] as List<dynamic>)
        (raw as Map)['link_id'] as String: <LinkPerson>[
          for (final p in raw['people'] as List<dynamic>)
            (
              userId: (p as Map)['user_id'] as String,
              name: p['name'] as String?,
              shared: p['shared'] == true,
            ),
        ],
    },
    sharedWithMe: <({String? owner, List<SharedMedicine> medicines})>[
      for (final raw in map['shared_with_me'] as List<dynamic>)
        (
          owner: (raw as Map)['owner_name'] as String?,
          medicines: <SharedMedicine>[
            for (final m in raw['medicines'] as List<dynamic>)
              (
                name: (m as Map)['name'] as String,
                dosage: m['dosage'] as String?,
                times: m['dose_times'] as String?,
                forPerson: m['for_person'] as String?,
              ),
          ],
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

  /// Whom this account may open its medicines to, and what was opened to it.
  Future<LinkMedicines> medicines();

  /// Opens or closes this account's medicines for one person of a linked home.
  Future<void> shareMedicines(String linkId, String userId, {required bool on});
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

  @override
  Future<LinkMedicines> medicines() async =>
      linkMedicinesFromJson(await _client.rpc<Object?>('zad_home_link_meds'));

  @override
  Future<void> shareMedicines(
    String linkId,
    String userId, {
    required bool on,
  }) async {
    final answer = await _client.rpc<Object?>(
      'zad_home_link_meds_set',
      params: <String, dynamic>{
        'p_link': linkId,
        'p_viewer': userId,
        'p_on': on,
      },
    );
    final map = answer! as Map;
    if (map['ok'] != true) {
      throw ServerRefusal('zad_home_link_meds_set', '${map['reason']}');
    }
  }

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

/// Medicine sharing across links; refetched after any change.
final FutureProvider<LinkMedicines> familyLinkMedicinesProvider =
    FutureProvider.autoDispose<LinkMedicines>(
      (ref) => ref.watch(familyLinksRemoteProvider).medicines(),
    );
