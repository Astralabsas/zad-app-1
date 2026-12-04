// The profile score is the server's: this only reads the answer. It is never
// computed here and a reply never carries a child's money.

import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/family/domain/member_score.dart';

FamilyMemberScores parse(Object? raw) => FamilyMemberScores.tryParse(raw);

void main() {
  test('reads the server score, parts and who looks after the member', () {
    final all = parse(<String, dynamic>{
      'ok': true,
      'members': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'm1',
          'percent': 54,
          'chores_done': 1,
          'chores_total': 3,
          'chores_part': 0.333,
          'goal_part': 0.5,
          'tasbiha_part': 1.0,
          'trees': 2,
          'invited_by_name': ' بابا ',
          'i_am_responsible': true,
        },
      ],
    });
    final s = all.of('m1');
    expect(s.percent, 54);
    expect((s.done, s.total, s.trees), (1, 3, 2));
    expect(s.goal, 0.5);
    expect(s.invitedByName, 'بابا');
    expect(s.iAmResponsible, isTrue);
  });

  test('nothing counts yet is null, not zero', () {
    final s = parse(<String, dynamic>{
      'ok': true,
      'members': <Map<String, dynamic>>[
        <String, dynamic>{'id': 'm1', 'percent': null, 'trees': 0},
      ],
    }).of('m1');
    expect(s.percent, isNull);
    expect(s.invitedByName, isNull);
  });

  test(
    'a refusal or junk reads as empty, and an unknown member as no score',
    () {
      for (final raw in <Object?>[
        null,
        'x',
        <String, dynamic>{'ok': false, 'reason': 'not_in_family'},
        <String, dynamic>{'ok': true, 'members': 3},
      ]) {
        expect(parse(raw).byId, isEmpty);
      }
      expect(
        const FamilyMemberScores(<String, MemberScore>{}).of('x').percent,
        isNull,
      );
    },
  );
}
