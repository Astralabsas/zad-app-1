/// E33 7.1: one family member's traits, as `zad_member_traits` allows this
/// viewer to see them. The privacy rules (no inference for a minor, none shown
/// to others before the adult approves) are the server's; nothing is inferred
/// or filtered here.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/providers.dart';

/// Something written about the member, or that they said themselves.
@immutable
class MemberFact {
  /// Creates one.
  const new({
    required this.id,
    required this.text,
    required this.source,
    required this.date,
    this.canDelete = false,
  });

  /// Reads one `facts` entry.
  factory fromJson(Map<String, dynamic> j) => MemberFact(
    id: j['id'] as String,
    text: j['text'] as String,
    source: j['source'] as String,
    date: DateTime.parse(j['date'] as String),
    canDelete: j['can_delete'] == true,
  );

  /// The row.
  final String id;

  /// The words.
  final String text;

  /// `you`, `member`, `holder` or `said`.
  final String source;

  /// When it was written.
  final DateTime date;

  /// Whether this viewer may delete it.
  final bool canDelete;
}

/// Something the server worked out from the member's own data.
@immutable
class MemberTrait {
  /// Creates one.
  const new({
    required this.key,
    required this.kind,
    required this.data,
    this.source = '',
    this.date,
    this.evidence = 0,
    this.windowDays = 0,
    this.confirmed = false,
    this.until,
  });

  /// Reads one `traits` or `muted` entry.
  factory fromJson(Map<String, dynamic> j) => MemberTrait(
    key: j['key'] as String,
    kind: j['kind'] as String,
    data: Map<String, dynamic>.from(j['data'] as Map),
    source: j['source'] as String? ?? '',
    date: DateTime.tryParse(j['date'] as String? ?? ''),
    evidence: (j['evidence'] as num?)?.toInt() ?? 0,
    windowDays: (j['window_days'] as num?)?.toInt() ?? 0,
    confirmed: j['confirmed'] == true,
    until: DateTime.tryParse(j['until'] as String? ?? ''),
  );

  /// What a verdict is recorded against.
  final String key;

  /// `spending`, `interest`, `commitment` or `appointment`.
  final String kind;

  /// What was found.
  final Map<String, dynamic> data;

  /// `transactions`, `obligations`, `subscriptions` or `appointments`.
  final String source;

  /// The latest record behind it.
  final DateTime? date;

  /// How many records stand behind it.
  final int evidence;

  /// The days looked back over; 0 for a standing record.
  final int windowDays;

  /// This viewer said "right".
  final bool confirmed;

  /// A muted one: hidden until then.
  final DateTime? until;
}

/// What this viewer may see of one member.
@immutable
class MemberTraits {
  /// Creates one.
  const new({
    required this.isMe,
    required this.inference,
    this.consent,
    this.canShare = false,
    this.canAdd = false,
    this.facts = const <MemberFact>[],
    this.traits = const <MemberTrait>[],
    this.muted = const <MemberTrait>[],
  });

  /// Reads the `zad_member_traits` answer.
  factory fromJson(Map<String, dynamic> j) {
    List<T> list<T>(String key, T Function(Map<String, dynamic>) read) => <T>[
      for (final e in j[key] as List<dynamic>? ?? const <dynamic>[])
        read(Map<String, dynamic>.from(e as Map)),
    ];
    return MemberTraits(
      isMe: j['is_me'] == true,
      inference: j['inference'] as String,
      consent: j['consent'] as String?,
      canShare: j['can_share'] == true,
      canAdd: j['can_add'] == true,
      facts: list('facts', MemberFact.fromJson),
      traits: list('traits', MemberTrait.fromJson),
      muted: list('muted', MemberTrait.fromJson),
    );
  }

  /// The viewer's own page.
  final bool isMe;

  /// `self`, `shared`, `minor`, `no_account`, `stopped` or `not_approved`.
  final String inference;

  /// `approved`, `stopped` or null (not decided).
  final String? consent;

  /// Whether there is a family to share with.
  final bool canShare;

  /// Whether this viewer may write a fact.
  final bool canAdd;

  /// Written or said.
  final List<MemberFact> facts;

  /// Inferred.
  final List<MemberTrait> traits;

  /// Called wrong by this viewer, still hidden.
  final List<MemberTrait> muted;
}

/// Reads and writes the member traits. `member` is a `family_members.id`, or
/// null for the account itself. Writes throw when the server refuses.
abstract interface class MemberTraitsRemote {
  /// What this viewer may see.
  Future<MemberTraits> fetch(String? member);

  /// Writes a fact about the member.
  Future<void> add(String? member, String text);

  /// Deletes a fact.
  Future<void> delete(String id);

  /// `right`, `wrong` (hides it for 30 days) or `clear`.
  Future<void> judge(String? member, String key, String verdict);

  /// The account's own choice: `approved`, `stopped` or `clear`.
  Future<void> consent(String status);
}

/// The real functions.
class SupabaseMemberTraitsRemote implements MemberTraitsRemote {
  /// Creates a remote over a Supabase client.
  const new(this._client);

  final SupabaseClient _client;

  Future<Map<String, dynamic>> _call(
    String function,
    Map<String, dynamic> params,
  ) async {
    final raw = await _client.rpc<dynamic>(function, params: params);
    final answer = Map<String, dynamic>.from(raw as Map);
    if (answer['ok'] != true) {
      throw StateError('$function refused: ${answer['reason']}');
    }
    return answer;
  }

  @override
  Future<MemberTraits> fetch(String? member) async => MemberTraits.fromJson(
    await _call('zad_member_traits', <String, dynamic>{'p_member': member}),
  );

  @override
  Future<void> add(String? member, String text) => _call(
    'zad_member_trait_add',
    <String, dynamic>{'p_member': member, 'p_text': text},
  );

  @override
  Future<void> delete(String id) =>
      _call('zad_member_trait_delete', <String, dynamic>{'p_id': id});

  @override
  Future<void> judge(String? member, String key, String verdict) => _call(
    'zad_member_trait_verdict',
    <String, dynamic>{'p_member': member, 'p_key': key, 'p_verdict': verdict},
  );

  @override
  Future<void> consent(String status) => _call(
    'zad_member_trait_consent_set',
    <String, dynamic>{'p_status': status},
  );
}

/// The remote, replaceable in tests.
final Provider<MemberTraitsRemote> memberTraitsRemoteProvider =
    Provider<MemberTraitsRemote>(
      (ref) => SupabaseMemberTraitsRemote(ref.watch(supabaseClientProvider)),
    );

/// One member's traits, read each time the card opens. No automatic retry.
final FutureProviderFamily<MemberTraits, String?> memberTraitsProvider =
    FutureProvider.autoDispose
    .family<MemberTraits, String?>(
      (ref, member) => ref
          .watch(memberTraitsRemoteProvider)
          .fetch(member)
          .timeout(kScreenReadTimeout),
      retry: (_, _) => null,
    );
