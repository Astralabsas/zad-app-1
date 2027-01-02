import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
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

Map<String, dynamic> _timerPush({
  String action = 'SET_NATIVE_TIMER',
  Object? durationSeconds = '600',
  String? label = 'الفرن',
}) => <String, dynamic>{
  'action': action,
  'durationSeconds': ?durationSeconds,
  'label': ?label,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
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
        enabled: false,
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

  test('setNativeAlarm forwards ringtone only when provided', () async {
    const channel = MethodChannel('zad/alarm');
    final calls = <MethodCall>[];
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return true;
        });
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    const req = AlarmRequest(hour: 7, minute: 15, label: 'Wake');
    await setNativeAlarm(req, ringtoneUri: 'content://alarm/custom');
    await setNativeAlarm(req);

    expect(calls[0].method, 'setAlarm');
    expect(calls[0].arguments, <String, Object>{
      'hour': 7,
      'minute': 15,
      'label': 'Wake',
      'days': <int>[],
      'ringtone': 'content://alarm/custom',
    });
    expect(calls[1].arguments, <String, Object>{
      'hour': 7,
      'minute': 15,
      'label': 'Wake',
      'days': <int>[],
    });
  });

  group('parseNativeTimerPayload', () {
    test('reads valid payloads, bounds, and seconds alias', () {
      final r = parseNativeTimerPayload(_timerPush())!;
      expect(r.durationSeconds, 600);
      expect(r.label, 'الفرن');
      expect(NativeTimerRequest.tryParse(_timerPush()), r);
      expect(
        parseNativeTimerPayload(_timerPush(durationSeconds: 1))!
            .durationSeconds,
        kMinNativeTimerSeconds,
      );
      expect(
        parseNativeTimerPayload(_timerPush(durationSeconds: 86400))!
            .durationSeconds,
        kMaxNativeTimerSeconds,
      );
      final alias = parseNativeTimerPayload(const <String, dynamic>{
        'action': kSetNativeTimerAction,
        'seconds': 90,
      })!;
      expect((alias.durationSeconds, alias.label), (90, ''));
      final longLabel = 'a' * 120;
      expect(
        parseNativeTimerPayload(_timerPush(label: longLabel))!.label.length,
        80,
      );
    });

    test('rejects bad actions, invalid types, and out-of-range durations', () {
      expect(parseNativeTimerPayload(_timerPush(action: 'OTHER')), isNull);
      expect(
        parseNativeTimerPayload(_timerPush(action: kSetNativeAlarmAction)),
        isNull,
      );
      expect(parseNativeTimerPayload(_timerPush(durationSeconds: 0)), isNull);
      expect(parseNativeTimerPayload(_timerPush(durationSeconds: -5)), isNull);
      expect(
        parseNativeTimerPayload(_timerPush(durationSeconds: 86401)),
        isNull,
      );
      expect(
        parseNativeTimerPayload(_timerPush(durationSeconds: 'abc')),
        isNull,
      );
      expect(
        parseNativeTimerPayload(_timerPush(durationSeconds: 12.5)),
        isNull,
      );
      expect(
        parseNativeTimerPayload(_timerPush(durationSeconds: null)),
        isNull,
      );
    });
  });

  test('timer payload round trip and notice text', () {
    final r = parseNativeTimerPayload(_timerPush())!;
    expect(timerFromPayload(r.toPayload()), r);
    expect(r.noticeText(zadL10nArabic), 'اضغط عشان أظبط المنبه ١٠:٠٠');
    const longTimer = NativeTimerRequest(durationSeconds: 3665, label: 'bake');
    expect(
      longTimer.noticeText(zadL10nArabic),
      'اضغط عشان أظبط المنبه ١:٠١:٠٥',
    );
    expect(timerFromPayload('home'), isNull);
    expect(timerFromPayload('nativeTimer:{bad'), isNull);
    expect(
      timerFromPayload('nativeTimer:{"durationSeconds":0,"label":""}'),
      isNull,
    );
  });

  group('handleNativeTimerPush', () {
    test('flag off: ignored, nothing called', () async {
      var calls = 0;
      final consumed = await handleNativeTimerPush(
        _timerPush(),
        inForeground: true,
        enabled: false,
        setter: (_) async => ++calls > 0,
        showNotice: (_) async => calls++,
      );
      expect(consumed, isFalse);
      expect(calls, 0);
    });

    test('foreground sets timer directly', () async {
      final set = <NativeTimerRequest>[];
      var notices = 0;
      final consumed = await handleNativeTimerPush(
        _timerPush(),
        inForeground: true,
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

    test('background shows notice, does not set', () async {
      var sets = 0;
      final notices = <NativeTimerRequest>[];
      final consumed = await handleNativeTimerPush(
        _timerPush(),
        inForeground: false,
        setter: (_) async => ++sets > 0,
        showNotice: (r) async => notices.add(r),
      );
      expect(consumed, isTrue);
      expect(sets, 0);
      expect(notices.length, 1);
    });

    test('invalid timer push is not consumed even when enabled', () async {
      final consumed = await handleNativeTimerPush(
        _timerPush(durationSeconds: '999999'),
        inForeground: true,
        showNotice: (_) async {},
      );
      expect(consumed, isFalse);
    });
  });

  group('setNativeTimer', () {
    const channel = MethodChannel('zad/alarm');

    tearDown(() {
      debugDefaultTargetPlatformOverride = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('returns false off Android and never throws', () async {
      expect(
        await setNativeTimer(
          const NativeTimerRequest(durationSeconds: 60, label: 'tea'),
        ),
        isFalse,
      );
    });

    test('invokes zad/alarm setTimer on Android with expected args', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) {
            calls.add(call);
            return Future<bool>.value(true);
          });

      final ok = await setNativeTimer(
        const NativeTimerRequest(durationSeconds: 600, label: 'oven'),
      );
      expect(ok, isTrue);
      expect(calls.length, 1);
      expect(calls.single.method, 'setTimer');
      expect(calls.single.arguments, <String, Object>{
        'durationSeconds': 600,
        'label': 'oven',
      });
    });

    test('rejects out-of-bounds durations without channel call', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      var invoked = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) {
            invoked = true;
            return Future<bool>.value(true);
          });

      expect(
        await setNativeTimer(const NativeTimerRequest(durationSeconds: 0)),
        isFalse,
      );
      expect(
        await setNativeTimer(const NativeTimerRequest(durationSeconds: 86401)),
        isFalse,
      );
      expect(invoked, isFalse);
    });

    test('catches platform errors and returns false', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            channel,
            (_) => Future<bool>.error(PlatformException(code: 'ERR')),
          );

      expect(
        await setNativeTimer(
          const NativeTimerRequest(durationSeconds: 30, label: 'x'),
        ),
        isFalse,
      );
    });
  });
}
