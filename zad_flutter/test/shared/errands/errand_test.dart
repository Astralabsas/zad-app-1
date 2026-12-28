// Errand.waitsForMe: true only for the three states where the card puts a
// two-button question to this member.

import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/errands/data/errand_inbox.dart';

const List<String> _allStatuses = <String>[
  'pending',
  'delivered',
  'accepted',
  'declined',
  'awaiting_approval',
  'approval_declined',
  'alt_proposed',
  'alt_accepted',
  'unavailable',
  'done',
  'expired',
];

Errand _errand({required String role, required String status}) =>
    Errand(id: '1', status: status, role: role, text: 'لبن');

void main() {
  group('Errand.waitsForMe', () {
    test('true for received when pending or delivered, false otherwise', () {
      for (final status in _allStatuses) {
        final expected = status == 'pending' || status == 'delivered';
        expect(
          _errand(role: 'received', status: status).waitsForMe,
          expected,
          reason: 'received/$status',
        );
      }
    });

    test('true for approve in every status', () {
      for (final status in _allStatuses) {
        expect(
          _errand(role: 'approve', status: status).waitsForMe,
          isTrue,
          reason: 'approve/$status',
        );
      }
    });

    test('true for sent only when alt_proposed, false otherwise', () {
      for (final status in _allStatuses) {
        final expected = status == 'alt_proposed';
        expect(
          _errand(role: 'sent', status: status).waitsForMe,
          expected,
          reason: 'sent/$status',
        );
      }
    });

    test('false for any other role', () {
      for (final status in <String>['pending', 'delivered', 'alt_proposed']) {
        expect(
          _errand(role: 'other', status: status).waitsForMe,
          isFalse,
          reason: 'other/$status',
        );
      }
    });
  });

  group('Errand.fromJson confirmed', () {
    Map<String, dynamic> row({Object? doneAt, bool includeDoneAt = true}) =>
        <String, dynamic>{
          'id': '1',
          'status': 'done',
          'role': 'sent',
          'text': 'لبن',
          if (includeDoneAt) 'done_at': doneAt,
        };

    test('true when done_at is present', () {
      expect(
        Errand.fromJson(row(doneAt: '2026-12-27T10:00:00Z')).confirmed,
        isTrue,
      );
    });

    test('false when done_at is null', () {
      expect(Errand.fromJson(row()).confirmed, isFalse);
    });

    test('false when done_at is omitted', () {
      expect(Errand.fromJson(row(includeDoneAt: false)).confirmed, isFalse);
    });

    test('false when done_at is empty', () {
      expect(Errand.fromJson(row(doneAt: '')).confirmed, isFalse);
    });
  });
}
