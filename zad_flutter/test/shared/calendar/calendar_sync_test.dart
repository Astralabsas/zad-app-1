import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/calendar/calendar_sync.dart';

void main() {
  test('channel rows become server events; unusable rows are dropped', () {
    final out = calendarEventsPayload(<Object?>[
      <String, Object?>{
        'ref': '7:1000',
        'title': 'Dentist',
        'begin': 1000,
        'location': 'Clinic',
      },
      <String, Object?>{
        'ref': '8:2000',
        'title': null,
        'begin': 2000.0,
        'location': null,
      },
      <String, Object?>{'title': 'no ref', 'begin': 1},
      <String, Object?>{'ref': '9:x', 'title': 'no time'},
      'junk',
    ]);
    expect(out, <Map<String, Object?>>[
      <String, Object?>{
        'ref': '7:1000',
        'title': 'Dentist',
        'starts_at': 1000,
        'location': 'Clinic',
      },
      <String, Object?>{'ref': '8:2000', 'title': '', 'starts_at': 2000},
    ]);
  });

  test('sync is due when never run or after six hours', () {
    final now = DateTime.utc(2026, 12, 22, 12);
    expect(calendarSyncDue(null, now), isTrue);
    expect(
      calendarSyncDue(now.subtract(const Duration(hours: 5, minutes: 59)), now),
      isFalse,
    );
    expect(
      calendarSyncDue(now.subtract(const Duration(hours: 6)), now),
      isTrue,
    );
  });

  test('every body carries the epoch', () {
    expect(calendarBody('E', forget: true), <String, Object?>{
      'epoch': 'E',
      'forget': true,
    });
    expect(
      calendarBody('E', events: <Map<String, Object?>>[]),
      <String, Object?>{'epoch': 'E', 'events': <Object?>[]},
    );
  });
}
