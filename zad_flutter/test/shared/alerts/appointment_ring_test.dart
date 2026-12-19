// Zad's ringing alarm, one customer at a time (owner, 2026-12-19): a family,
// people on their own, girls and women, a child, and the cases around them.

import 'package:flutter_local_notifications/flutter_local_notifications.dart'
    show DateTimeComponents;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/alerts/data/appointment_rings.dart';
import 'package:zad/shared/alerts/data/push_platform.dart';
import 'package:zad/shared/alerts/domain/appointment_ring.dart';

RingAppointment _appt(
  String title,
  DateTime startsAt, {
  int remind = 0,
  String recurrence = 'once',
  String? who,
}) => (
  id: title,
  title: title,
  startsAt: startsAt,
  remindMinutesBefore: remind,
  recurrence: recurrence,
  forPerson: who,
);

void main() {
  late tz.Location cairo;
  late tz.Location istanbul;
  late tz.Location newYork;

  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
    cairo = tz.getLocation('Africa/Cairo');
    istanbul = tz.getLocation('Europe/Istanbul');
    newYork = tz.getLocation('America/New_York');
  });

  group('customers', () {
    test('a mother: her daughter’s doctor rings half an hour before, in the '
        'daughter’s name, and shows the visit’s own time', () {
      final a = _appt(
        'دكتور الأسنان',
        tz.TZDateTime(cairo, 2026, 12, 20, 17).toUtc(),
        remind: 30,
        who: 'سلمى',
      );
      final ring = nextRing(a, tz.TZDateTime(cairo, 2026, 12, 19, 12))!;
      expect(ring.at, tz.TZDateTime(cairo, 2026, 12, 20, 16, 30));
      expect(ring.repeat, isNull);
      final notice = ringNoticeFor(a, ring.at, zadL10nArabic);
      expect(notice.title, 'سلمى: دكتور الأسنان');
      expect(notice.body, contains('5:00'));
    });

    test('a father: taking the children to school, every day', () {
      final a = _appt(
        'توصيل المدرسة',
        tz.TZDateTime(cairo, 2026, 12, 1, 7).toUtc(),
        recurrence: 'daily',
      );
      final ring = nextRing(a, tz.TZDateTime(cairo, 2026, 12, 19, 12))!;
      expect(ring.at, tz.TZDateTime(cairo, 2026, 12, 20, 7));
      expect(ring.repeat, DateTimeComponents.time);
    });

    test('a student in Istanbul: her course on the same weekday', () {
      final a = _appt(
        'كورس التركي',
        tz.TZDateTime(istanbul, 2026, 12, 1, 18).toUtc(),
        recurrence: 'weekly',
      );
      final ring = nextRing(a, tz.TZDateTime(istanbul, 2026, 12, 15, 18))!;
      expect(ring.at, tz.TZDateTime(istanbul, 2026, 12, 22, 18));
      expect(ring.repeat, DateTimeComponents.dayOfWeekAndTime);
    });

    test('a man on his own: the rent on the 31st skips the short months', () {
      final a = _appt(
        'الإيجار',
        tz.TZDateTime(cairo, 2027, 1, 31, 10).toUtc(),
        recurrence: 'monthly',
      );
      final ring = nextRing(a, tz.TZDateTime(cairo, 2027, 2, 2))!;
      expect(ring.at, tz.TZDateTime(cairo, 2027, 3, 31, 10));
      expect(ring.repeat, isNull);
    });

    test('abroad: 7:00 stays 7:00 when the clocks change', () {
      final a = _appt(
        'شغل',
        tz.TZDateTime(newYork, 2027, 3, 1, 7).toUtc(),
        recurrence: 'daily',
      );
      final ring = nextRing(a, tz.TZDateTime(newYork, 2027, 3, 14, 12))!;
      expect(ring.at, tz.TZDateTime(newYork, 2027, 3, 15, 7));
    });

    test('water every hour does not ring', () {
      final a = _appt('مية', DateTime.utc(2027), recurrence: 'hourly');
      expect(nextRing(a, tz.TZDateTime(cairo, 2026, 12, 19)), isNull);
    });

    test('a time already gone does not ring', () {
      final now = tz.TZDateTime(cairo, 2026, 12, 19, 12);
      expect(nextRing(_appt('فات', now.toUtc()), now), isNull);
    });
  });

  group('payload', () {
    const notice = RingNotice(
      id: 'a1',
      title: 'معاد',
      body: 'معادك الساعة 5:00',
      done: 'تمام',
      snooze: 'أجّل 10 دقايق',
    );

    test('round trip, and its two ids never meet', () {
      final back = RingNotice.fromPayload(notice.toPayload())!;
      expect(back.title, notice.title);
      expect(back.snooze, notice.snooze);
      expect(back.notificationId, notice.notificationId);
      expect(notice.snoozeId, isNot(notice.notificationId));
    });

    test('anything else is not a ring', () {
      expect(RingNotice.fromPayload(null), isNull);
      expect(RingNotice.fromPayload('home'), isNull);
      expect(RingNotice.fromPayload('ring:{'), isNull);
      expect(RingNotice.fromPayload('ring:{"id":"a"}'), isNull);
    });

    test('a ring opens its own screen, not home', () {
      RingNotice? rang;
      var opened = false;
      routeNotificationResponse(
        actionId: null,
        payload: notice.toPayload(),
        onOpened: (_) => opened = true,
        onRing: (n) => rang = n,
      );
      expect(rang?.id, 'a1');
      expect(opened, isFalse);
    });
  });

  group('push from Telegram', () {
    final data = <String, dynamic>{
      'action': kRingPushAction,
      'id': 'a1',
      'name': 'دكتور',
      'starts_at': '2026-12-20T15:00:00Z',
      'remind': '15',
      'recurrence': 'weekly',
      'for_person': '',
    };

    test('read whole', () {
      final push = ringFromPush(data)!;
      expect(push.cancelled, isFalse);
      expect(push.appointment.remindMinutesBefore, 15);
      expect(push.appointment.recurrence, 'weekly');
      expect(push.appointment.forPerson, isNull);
    });

    test('a cancellation needs only the id; a broken one is refused', () {
      final gone = ringFromPush(<String, dynamic>{
        'action': kRingPushAction,
        'id': 'a1',
        'cancelled': '1',
      })!;
      expect(gone.cancelled, isTrue);
      expect(ringFromPush(<String, dynamic>{...data, 'id': ''}), isNull);
      expect(ringFromPush(<String, dynamic>{...data, 'name': ''}), isNull);
      expect(
        ringFromPush(<String, dynamic>{...data, 'starts_at': 'x'}),
        isNull,
      );
      expect(ringFromPush(<String, dynamic>{...data, 'action': 'x'}), isNull);
    });
  });
}
