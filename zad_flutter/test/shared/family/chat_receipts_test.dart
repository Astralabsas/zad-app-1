// What the server says about the chat besides its messages (20261129210000).
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/family/domain/family_life.dart';

void main() {
  test('reads the server answer and knows who read after a message', () {
    final r = ChatReceipts.fromJson(const <String, dynamic>{
      'reads': <Map<String, dynamic>>[
        <String, dynamic>{
          'member_id': 'm2',
          'last_read_at': '2026-11-29T10:00:00Z',
        },
      ],
      'typing': <String>['m3'],
    });
    expect(r.typing, <String>['m3']);
    expect(r.readAfter(DateTime.utc(2026, 11, 29, 9)), isTrue);
    expect(r.readAfter(DateTime.utc(2026, 11, 29, 11)), isFalse);
    expect(ChatReceipts.empty.readAfter(DateTime.utc(2026)), isFalse);
    expect(r.readAfter(null), isFalse);
  });
}
