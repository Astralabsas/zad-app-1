// The chat's server answer (zad_family_chat_state) as the app reads it:
// ticks, presence that stays null when the server hides it, attachments.
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/family/domain/family_chat_state.dart';
import 'package:zad/shared/family/domain/family_life.dart';

void main() {
  test('ticks: sent, delivered, read only when everyone visible read it', () {
    expect(const MessageReceipt(recipients: 2).ticks, ReceiptTicks.sent);
    expect(
      const MessageReceipt(recipients: 2, delivered: 1).ticks,
      ReceiptTicks.delivered,
    );
    expect(
      const MessageReceipt(recipients: 2, delivered: 2, read: 1).ticks,
      ReceiptTicks.delivered,
    );
    expect(
      const MessageReceipt(recipients: 2, delivered: 2, read: 2).ticks,
      ReceiptTicks.read,
    );
    // Nobody can see it (a lone member): never «read».
    expect(const MessageReceipt().ticks, ReceiptTicks.sent);
  });

  test(
    'fromJson reads presence, typing and receipts; null presence stays null',
    () {
      final state = FamilyChatState.fromJson(const <String, dynamic>{
        'presence': <Map<String, dynamic>>[
          <String, dynamic>{
            'member_id': 'm2',
            'last_seen_at': '2026-11-29T10:00:00Z',
          },
          <String, dynamic>{'member_id': 'm3', 'last_seen_at': null},
        ],
        'typing': <String>['m2'],
        'receipts': <String, dynamic>{
          'x1': <String, dynamic>{
            'recipients': 2,
            'delivered': 2,
            'read': 1,
            'readers': <Map<String, dynamic>>[
              <String, dynamic>{
                'member_id': 'm2',
                'read_at': '2026-11-29T10:01:00Z',
              },
              <String, dynamic>{'member_id': 'm3', 'read_at': null},
            ],
          },
        },
      });
      expect(state.lastSeen['m2'], DateTime.utc(2026, 11, 29, 10));
      expect(state.lastSeen.containsKey('m3'), isTrue);
      expect(state.lastSeen['m3'], isNull);
      expect(state.typing, <String>{'m2'});
      final receipt = state.receipts['x1']!;
      expect(receipt.read, 1);
      expect(receipt.readers.first.readAt, isNotNull);
      expect(receipt.readers.last.readAt, isNull);
    },
  );

  test('an empty or odd answer is an empty state, not a crash', () {
    final state = FamilyChatState.fromJson(const <String, dynamic>{
      'presence': 'x',
      'receipts': <String, dynamic>{'a': 3},
    });
    expect(state.lastSeen, isEmpty);
    expect(state.receipts, isEmpty);
  });

  test(
    'an image message reads its attachment; text and broken ones do not',
    () {
      const ok = FamilyMessage(
        id: '1',
        senderId: 'm1',
        message: 'x.jpg',
        type: FamilyMessageType.image,
        metadata:
            '{"path":"f/u/a.jpg","name":"x.jpg","mime":"image/jpeg","size":10}',
      );
      expect(ok.attachment?.path, 'f/u/a.jpg');
      expect(ok.attachment?.size, 10);
      expect(
        const FamilyMessage(
          id: '2',
          senderId: 'm1',
          message: 'hi',
          type: FamilyMessageType.text,
          metadata: '{"path":"f/u/a.jpg","name":"x"}',
        ).attachment,
        isNull,
      );
      expect(
        const FamilyMessage(
          id: '3',
          senderId: 'm1',
          message: 'x',
          type: FamilyMessageType.file,
          metadata: 'not json',
        ).attachment,
        isNull,
      );
      expect(FamilyMessageType.fromWire('FILE'), FamilyMessageType.file);
    },
  );
}
