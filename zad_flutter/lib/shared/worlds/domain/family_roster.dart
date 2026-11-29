/// `zad_view_family_roster()`, read defensively.
library;

/// One member of the roster.
class RosterMember {
  /// Creates a member.
  const new({
    required this.id,
    required this.userId,
    required this.name,
    required this.isMe,
    required this.kind,
    required this.role,
    this.householdMemberId,
    this.avatar,
    this.lastSeenAt,
    this.missedDoses,
    this.openTasks,
  });

  /// Reads one entry, or null when it has no id.
  static RosterMember? tryParse(Object? j) {
    if (j is! Map) return null;
    final id = j['id'];
    if (id is! String || id.isEmpty) return null;
    final avatar = (j['avatar'] as String?)?.trim();
    return RosterMember(
      id: id,
      userId: (j['user_id'] as String?) ?? '',
      name: ((j['name'] as String?) ?? '').trim(),
      isMe: j['is_me'] == true,
      kind: (j['kind'] as String?) ?? 'adult',
      role: (j['role'] as String?) ?? 'member',
      householdMemberId: _nonEmpty(j['household_member_id']),
      avatar: avatar == null || avatar.isEmpty ? null : avatar,
      lastSeenAt: DateTime.tryParse('${j['last_seen_at']}'),
      missedDoses: (j['missed_doses'] as num?)?.toInt(),
      openTasks: (j['open_tasks'] as num?)?.toInt(),
    );
  }

  /// `family_members.id`.
  final String id;

  /// The account.
  final String userId;

  /// `zad_household_members.id` of this person in the viewer's household,
  /// the key `zad_view_family(p_member_id)` takes; null when there is none.
  final String? householdMemberId;

  /// The display name.
  final String name;

  /// Whether it is the viewer.
  final bool isMe;

  /// `adult` or `child`.
  final String kind;

  /// `admin`, `member` or `child`.
  final String role;

  /// A picture URL or an emoji, as the server stored it.
  final String? avatar;

  /// When they were last in the app.
  final DateTime? lastSeenAt;

  /// Missed doses; null when hidden from the viewer.
  final int? missedDoses;

  /// Open tasks; null when hidden from the viewer.
  final int? openTasks;

  /// Whether [avatar] is a picture address rather than an emoji.
  bool get avatarIsUrl {
    final a = avatar;
    return a != null && (a.startsWith('http://') || a.startsWith('https://'));
  }
}

/// The roster.
class FamilyRoster {
  /// Creates one.
  const new(this.members);

  /// Reads an answer. Null when it is no map, `ok` is not true, or there is
  /// nobody in it — the caller then falls back to its own list.
  static FamilyRoster? tryParse(Object? json) {
    if (json is! Map || json['ok'] != true || json['members'] is! List) {
      return null;
    }
    final m = <RosterMember>[
      for (final e in json['members'] as List) ?RosterMember.tryParse(e),
    ];
    return m.isEmpty ? null : FamilyRoster(m);
  }

  /// The members, the viewer first.
  final List<RosterMember> members;

  /// One member by `family_members.id`.
  RosterMember? byId(String id) => members.where((m) => m.id == id).firstOrNull;
}

/// A member shows as online when seen less than this long ago.
const Duration kOnlineWindow = Duration(minutes: 2);

String? _nonEmpty(Object? v) => v is String && v.isNotEmpty ? v : null;
