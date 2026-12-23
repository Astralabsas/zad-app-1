// «اظبط منبّه»: the picked time and name go to the clock channel, success is
// said only when it answered true, and kids mode and iPhone show nothing.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/appointments/presentation/set_alarm_button.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';

const MethodChannel _channel = MethodChannel('zad/alarm');

void main() {
  Future<void> pump(WidgetTester tester, {bool kids = false}) =>
      tester.pumpWidget(
        ProviderScope(
          overrides: [kidsModeActiveProvider.overrideWithValue(kids)],
          child: const MaterialApp(
            locale: Locale('en'),
            localizationsDelegates: ZadL10n.localizationsDelegates,
            supportedLocales: ZadL10n.supportedLocales,
            home: Scaffold(body: SetAlarmButton()),
          ),
        ),
      );

  for (final answer in <bool>[true, false]) {
    testWidgets('the clock answers $answer', (tester) async {
      final calls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        _channel,
        (call) async {
          calls.add(call);
          return answer;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          _channel,
          null,
        ),
      );
      await pump(tester);

      await tester.tap(find.text('Set an alarm'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Work');
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(calls.single.method, 'setAlarm');
      expect(calls.single.arguments, <String, Object>{
        'hour': 7,
        'minute': 0,
        'label': 'Work',
        'days': <int>[],
      });
      expect(
        find.textContaining('Alarm set for'),
        answer ? findsOneWidget : findsNothing,
      );
      expect(
        find.textContaining('Could not set'),
        answer ? findsNothing : findsOneWidget,
      );
    });
  }

  testWidgets('hidden in kids mode', (tester) async {
    await pump(tester, kids: true);
    expect(find.byType(OutlinedButton), findsNothing);
  });

  testWidgets('hidden on iPhone', (tester) async {
    await pump(tester);
    expect(find.byType(OutlinedButton), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
