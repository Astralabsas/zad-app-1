/// The family as nodes of the brain map: the people Zad knows, read from the
/// roster the family world already reads (`zad_view_family_roster`). The
/// server decides who the viewer may see (a minor sees only themself; a
/// child's row is for the admin), so nothing is filtered here.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/domain/family_roster.dart';

/// One person on the map.
@immutable
class BrainMemberNode {
  /// Creates a node.
  const new({required this.id, required this.name, required this.online});

  /// `family_members.id`.
  final String id;

  /// What the map calls them; their first name.
  final String name;

  /// Seen in the app a moment ago.
  final bool online;

  /// The letter in the disc.
  String get initial =>
      name.isEmpty ? '' : String.fromCharCode(name.runes.first);

  @override
  bool operator ==(Object other) =>
      other is BrainMemberNode &&
      other.id == id &&
      other.name == name &&
      other.online == online;

  @override
  int get hashCode => Object.hash(id, name, online);
}

/// The family's nodes; empty with no family, no roster, or while it loads.
final Provider<List<BrainMemberNode>> brainMemberNodesProvider =
    Provider.autoDispose<List<BrainMemberNode>>((ref) {
      final roster = ref.watch(familyRosterProvider).value;
      if (roster == null) return const <BrainMemberNode>[];
      final now = ref.read(nowProvider)();
      return <BrainMemberNode>[
        for (final m in roster.members)
          BrainMemberNode(
            id: m.id,
            name: m.name.split(' ').first,
            online:
                m.lastSeenAt != null &&
                now.difference(m.lastSeenAt!) < kOnlineWindow,
          ),
      ];
    });
