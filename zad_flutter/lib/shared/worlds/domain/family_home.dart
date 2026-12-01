/// `zad_view_family_home()`, read defensively.
library;

import 'package:zad/shared/worlds/domain/family_roster.dart';
import 'package:zad/shared/worlds/domain/world_view.dart';

/// The family's shared home: the server's numbers and who lives there.
class FamilyHome {
  /// Creates one.
  const new({
    this.isMinor = false,
    this.numbers = const <String, double?>{},
    this.members = const <RosterMember>[],
  });

  /// Reads an answer. Null when it is no map, `ok` is not true, or it carries
  /// neither a number nor a member.
  static FamilyHome? tryParse(Object? json) {
    final view = WorldView.tryParse(json);
    if (view == null || json is! Map) return null;
    final members =
        FamilyRoster.tryParse(json)?.members ?? const <RosterMember>[];
    if (members.isEmpty && view.numbers.values.every((v) => v == null)) {
      return null;
    }
    return FamilyHome(
      isMinor: json['relation'] == 'minor',
      numbers: view.numbers,
      members: members,
    );
  }

  /// Whether the server answered for a child.
  final bool isMinor;

  /// `numbers`, key to value; what the server did not send reads as null.
  final Map<String, double?> numbers;

  /// The members, as the roster gives them.
  final List<RosterMember> members;
}
