import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/alerts/application/local_reminders.dart';

void main() {
  test('only an explicit false silences the on-device prayer reminders', () {
    expect(prayerRemindersAllowed(prayerMode: null), isTrue);
    expect(prayerRemindersAllowed(prayerMode: true), isTrue);
    expect(prayerRemindersAllowed(prayerMode: false), isFalse);
  });
}
