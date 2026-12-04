/// The live conversation with a human support agent (migration
/// 20261206100000). The server is the authority: it opens one handoff per
/// account, relays the customer's lines to the team, and closes it (by either
/// side, or after three idle hours). While it is open the assistant is silent.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/providers.dart';

/// One line of a support ticket's conversation.
typedef SupportLine = ({
  int id,
  String ticketId,
  String sender,
  String body,
  DateTime createdAt,
});

/// The live handoff.
abstract interface class SupportLive {
  /// The latest lines of this account's tickets, oldest first, kept live.
  Stream<List<SupportLine>> lines();

  /// The open handoff's ticket, or null.
  Future<String?> openTicket();

  /// Asks for a person, with the assistant's chat so far.
  Future<void> start(List<({String text, bool isUser})> conversation);

  /// Sends one line to the agent; false when the handoff is no longer open.
  Future<bool> say(String text);

  /// Ends the handoff from the customer's side.
  Future<void> end();
}

/// [SupportLive] over Supabase.
class SupabaseSupportLive implements SupportLive {
  /// Creates the handoff over a client.
  const new(this._client);

  final SupabaseClient _client;

  @override
  Stream<List<SupportLine>> lines() => _client
      .from('zad_support_messages')
      .stream(primaryKey: <String>['id'])
      .order('id')
      .limit(100)
      .map(
        (rows) => <SupportLine>[
          for (final r in rows)
            (
              id: r['id'] as int,
              ticketId: r['ticket_id'] as String,
              sender: r['sender'] as String,
              body: r['body'] as String,
              createdAt: DateTime.parse(r['created_at'] as String),
            ),
        ]..sort((a, b) => a.id.compareTo(b.id)),
      );

  @override
  Future<String?> openTicket() async {
    final data = await _client.rpc<dynamic>('zad_support_my_state');
    return data is Map ? data['ticket_id'] as String? : null;
  }

  @override
  Future<void> start(List<({String text, bool isUser})> conversation) async {
    final data = await _client.rpc<dynamic>(
      'zad_support_my_start',
      params: <String, dynamic>{
        'p_conversation': <Map<String, dynamic>>[
          for (final m in conversation)
            <String, dynamic>{'text': m.text, 'isUser': m.isUser},
        ],
      },
    );
    if (data is! Map || data['ok'] != true) {
      throw StateError('support handoff did not open: $data');
    }
  }

  @override
  Future<bool> say(String text) async {
    final data = await _client.rpc<dynamic>(
      'zad_support_my_say',
      params: <String, dynamic>{
        'p_text': text,
        'p_key': 'app:${DateTime.now().microsecondsSinceEpoch}',
      },
    );
    return data is Map && data['ok'] == true;
  }

  @override
  Future<void> end() => _client.rpc<dynamic>('zad_support_my_end');
}

/// The live support handoff.
final supportLiveProvider = Provider<SupportLive>(
  (ref) => SupabaseSupportLive(ref.watch(supabaseClientProvider)),
);
