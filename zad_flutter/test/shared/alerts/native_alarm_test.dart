import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/alerts/data/native_alarm.dart';

Map<String, dynamic> _push({
  String action = 'SET_NATIVE_ALARM',
  String hour = '6',
  String minute = '30',
  String label = 'الفجر',
  String? days = '[4,5]',
}) => <String, dynamic>{
  'action': action,
  'hour': hour,
  'minute': minute,
  'label': label,
  'days': ?days,
};

void main() {
  group('parseNativeAlarm', () {
    test('reads the server push; days 1=Mon..7=Sun become Calendar ints', () {
      final r = parseNativeAlarm(_push())!;
      expect((r.hour, r.minute, r.label), (6, 30, 'الفجر'));
      expect(r.days, <int>[5, 6]); // Thursday, Friday
      expect(parseNativeAlarm(_push(days: '[7,6]'))!.days, <int>[1, 7]);
    });

    test('day names and no days', () {
      expect(parseNativeAlarm(_push(days: '["sat","Fri"]'))!.days, <int>[7, 6]);
      expect(parseNativeAlarm(_push(days: '[]'))!.days, isEmpty);
      expect(parseNativeAlarm(_push(days: null))!.days, isEmpty);
    });

    test('rejects bad input', () {
      expect(parseNativeAlarm(_push(action: 'OTHER')), isNull);
      expect(parseNativeAlarm(_push(hour: '24')), isNull);
      expect(parseNativeAlarm(_push(hour: '-1')), isNull);
      expect(parseNativeAlarm(_push(minute: '60')), isNull);
      expect(parseNativeAlarm(_push(hour: 'x')), isNull);
      expect(parseNativeAlarm(_push(days: '[8]')), isNull);
      expect(parseNativeAlarm(_push(days: '["funday"]')), isNull);
      expect(parseNativeAlarm(_push(days: 'not json')), isNull);
    });
  });

  test('payload round trip and notice text', () {
    final r = parseNativeAlarm(_push(minute: '0'))!;
    expect(alarmFromPayload(r.toPayload()), r);
    expect(r.noticeText(zadL10nArabic), 'اضغط عشان أظبط المنبه ٦:٠٠');
    expect(alarmFromPayload('home'), isNull);
    expect(alarmFromPayload('nativeAlarm:{bad'), isNull);
  });

  group('handleNativeAlarmPush', () {
    test('flag off: ignored, nothing called', () async {
      var calls = 0;
      final consumed = await handleNativeAlarmPush(
        _push(),
        inForeground: true,
        setter: (_) async => ++calls > 0,
        showNotice: (_) async => calls++,
      );
      expect(consumed, isFalse);
      expect(calls, 0);
    });

    test('foreground sets it directly', () async {
      final set = <AlarmRequest>[];
      var notices = 0;
      final consumed = await handleNativeAlarmPush(
        _push(),
        inForeground: true,
        enabled: true,
        setter: (r) async {
          set.add(r);
          return true;
        },
        showNotice: (_) async => notices++,
      );
      expect(consumed, isTrue);
      expect(set.length, 1);
      expect(notices, 0);
    });

    test('background shows the notice, does not set', () async {
      var sets = 0;
      final notices = <AlarmRequest>[];
      final consumed = await handleNativeAlarmPush(
        _push(),
        inForeground: false,
        enabled: true,
        setter: (_) async => ++sets > 0,
        showNotice: (r) async => notices.add(r),
      );
      expect(consumed, isTrue);
      expect(sets, 0);
      expect(notices.length, 1);
    });

    test('suggestion in foreground waits for a tap', () async {
      var sets = 0;
      var notices = 0;
      await handleNativeAlarmPush(
        {..._push(), 'suggest': '1'},
        inForeground: true,
        enabled: true,
        setter: (_) async => ++sets > 0,
        showNotice: (_) async => notices++,
      );
      expect(sets, 0);
      expect(notices, 1);
    });

    test('invalid push is not consumed even when on', () async {
      final consumed = await handleNativeAlarmPush(
        _push(hour: '99'),
        inForeground: true,
        enabled: true,
        showNotice: (_) async {},
      );
      expect(consumed, isFalse);
    });
  });

  test('setNativeAlarm is false off Android and never throws', () async {
    expect(
      await setNativeAlarm(const AlarmRequest(hour: 6, minute: 0, label: 'x')),
      isFalse,
    );
  });
}
