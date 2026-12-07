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

  test('refusal or junk is null', () {
    expect(learnedLogFromJson(<String, dynamic>{'ok': false}), isNull);
    expect(learnedLogFromJson(null), isNull);
  });
}
