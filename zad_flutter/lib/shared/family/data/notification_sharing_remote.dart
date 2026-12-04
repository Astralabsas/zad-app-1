/// Who may see what Zad learned from this account's notifications
/// (`zad_notification_sharing`, migration 20261202120000). Unknown is
/// private: the owner is asked once per member, and the server enforces it.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/commit_my_intent.dart';
import 'package:zad/core/data/providers.dart';

/// The members still to be asked about, and those already allowed.
typedef NotificationSharing = ({List<String> ask, List<String> allowed});

/// One shared item: a title and, when it has one, its date. Never the
/// notification's text, an amount or a code — the server does not send them.
typedef SharedNotificationItem = ({String title, DateTime? at});

/// Reads and answers the sharing of learned notification items.
abstract interface class NotificationSharingRemote {
  /// The open questions and the standing yeses.
  Future<NotificationSharing> mine();

  /// Allows or stops [viewerId], through the one door.
  Future<void> set(String viewerId, {required bool allow});

  /// What [ownerId] shares with this account; empty when private.
  Future<List<SharedNotificationItem>> items(String ownerId);
}

/// Reads `zad_view_notification_items`: life events by title, offers by item
/// and store. A refusal («private») is an empty list.
List<SharedNotificationItem> sharedItemsFromJson(Object? json) {
  if (json is! Map || json['ok'] != true) {
    return const <SharedNotificationItem>[];
  }
  List<Map<dynamic, dynamic>> rows(String key) =>
      ((json[key] as List?) ?? const <dynamic>[])
          .whereType<Map<dynamic, dynamic>>()
          .toList();
  DateTime? date(Object? v) => v is String ? DateTime.tryParse(v) : null;
  return <SharedNotificationItem>[
    for (final e in rows('life_events'))
      if (e['title'] case final String title when title.isNotEmpty)
        (title: title, at: date(e['event_at'])),
    for (final o in rows('offers'))
      if (o['item'] case final String item when item.isNotEmpty)
        (
          title: <String>[
            item,
            if (o['store'] case final String s when s.isNotEmpty) s,
          ].join(' — '),
          at: date(o['expires_at']),
        ),
  ];
}

/// Over Supabase.
class SupabaseNotificationSharingRemote implements NotificationSharingRemote {
  /// Creates the remote.
  const new(this._client);

  final SupabaseClient _client;

  @override
  Future<NotificationSharing> mine() async {
    final answer = await _client.rpc<Object?>(
      'zad_notification_sharing_questions',
    );
    if (answer is! Map || answer['ok'] != true) {
      throw StateError('sharing questions refused: $answer');
    }
    // RLS: the account's own decisions only.
    final rows = await _client
        .from('zad_notification_sharing')
        .select('viewer_user_id')
        .eq('allowed', true);
    return (
      ask: <String>[
        for (final q in (answer['ask'] as List?) ?? const <dynamic>[])
          if (q is Map && q['viewer_user_id'] is String)
            q['viewer_user_id'] as String,
      ],
      allowed: <String>[for (final r in rows) r['viewer_user_id'] as String],
    );
  }

  @override
  Future<void> set(String viewerId, {required bool allow}) async {
    await commitMyIntent(
      _client,
      kind: 'learned.share_set',
      clientEventId:
          'share_set:$viewerId:$allow:'
          '${DateTime.now().microsecondsSinceEpoch}',
      payload: <String, dynamic>{'viewer_user_id': viewerId, 'allow': allow},
    );
  }

  @override
  Future<List<SharedNotificationItem>> items(String ownerId) async =>
      sharedItemsFromJson(
        await _client.rpc<Object?>(
          'zad_view_notification_items',
          params: <String, dynamic>{'p_owner': ownerId},
        ),
      );
}

/// The remote.
final notificationSharingRemoteProvider = Provider<NotificationSharingRemote>(
  (ref) => SupabaseNotificationSharingRemote(ref.watch(supabaseClientProvider)),
);

/// This account's questions and yeses. No retry: the card is simply absent
/// until the screen is opened again.
final FutureProvider<NotificationSharing> notificationSharingProvider =
    FutureProvider.autoDispose<NotificationSharing>(
      (ref) => ref.watch(notificationSharingRemoteProvider).mine(),
      retry: (_, _) => null,
    );

/// What one member shares with this account.
final FutureProviderFamily<List<SharedNotificationItem>, String>
sharedNotificationItemsProvider = FutureProvider.autoDispose
    .family<List<SharedNotificationItem>, String>(
      (ref, ownerId) =>
          ref.watch(notificationSharingRemoteProvider).items(ownerId),
      retry: (_, _) => null,
    );
