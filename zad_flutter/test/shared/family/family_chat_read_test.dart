// The unread count is the incoming messages written after last_read_at.
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/family/application/family_chat_read.dart';
import 'package:zad/shared/family/domain/family_life.dart';

FamilyMessage _m(String id, String from, DateTime? at) => FamilyMessage(
  id: id,
  senderId: from,
  message: 'x',
  type: FamilyMessageType.text,
  createdAt: at,
);

void main() {
  final t0 = DateTime.utc(2026, 12, 1, 10);
  test('counts only incoming messages after last_read_at', () {
    final msgs = <FamilyMessage>[
      _m('1', 'sara', t0.subtract(const Duration(minutes: 5))),
      _m('2', 'sara', t0.add(const Duration(minutes: 1))),
      _m('3', 'me', t0.add(const Duration(minutes: 2))),
      _m('4', 'baba', t0.add(const Duration(minutes: 3))),
      _m('5', 'baba', null),
    ];
    expect(unreadFamilyMessages(messages: msgs, me: 'me', lastRead: t0), 2);
  });

  test('a chat never seen counts nothing', () {
    expect(
      unreadFamilyMessages(
        messages: <FamilyMessage>[_m('1', 'sara', t0)],
        me: 'me',
        lastRead: null,
      ),
      0,
    );
  });
}
