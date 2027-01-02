import 'package:flutter_test/flutter_test.dart';
import 'package:zad/features/brain/domain/learned_log.dart';

void main() {
  test('parses pending and log', () {
    final r = learnedLogFromJson(<String, dynamic>{
      'ok': true,
      'pending': <dynamic>[
        <String, dynamic>{'id': 'a', 'summary': ' قهوة '},
      ],
      'log': <dynamic>[
        <String, dynamic>{'summary': 'x', 'at': '2026-12-01T10:00:00Z'},
        <String, dynamic>{'summary': null, 'at': 'bad'},
      ],
    })!;
    expect(r.pending.single.summary, 'قهوة');
    expect(r.log, hasLength(2));
    expect(r.log.first.at, isNotNull);
    expect(r.log.last.summary, '');
    expect(r.log.last.at, isNull);
  });

  test('parses plans, and a missing plans key is an empty list', () {
    final r = learnedLogFromJson(<String, dynamic>{
      'ok': true,
      'plans': <dynamic>[
        <String, dynamic>{
          'label': ' خطة ',
          'result': 'done_part',
          'result_value': 60,
          'result_at': '2026-12-01T10:00:00Z',
        },
      ],
    })!;
    expect(r.plans.single.label, 'خطة');
    expect(r.plans.single.result, 'done_part');
    expect(r.plans.single.resultValue, 60);
    expect(r.plans.single.at, isNotNull);

    final old = learnedLogFromJson(<String, dynamic>{
      'ok': true,
      'log': <dynamic>[],
    })!;
    expect(old.plans, isEmpty);
  });

  test('refusal or junk is null', () {
    expect(learnedLogFromJson(<String, dynamic>{'ok': false}), isNull);
    expect(learnedLogFromJson(null), isNull);
  });
}
