// A medicine's times go to the phone's clock app as daily alarms, one per
// dose, only after a yes, and success is said only when every one was taken.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_clock_button.dart';
import 'package:zad/shared/pharmacy/domain/dose_time.dart';
import 'package:zad/shared/pharmacy/domain/medicine.dart';

const MethodChannel _channel = MethodChannel('zad/alarm');

class _TwoTimes extends Fake implements Medicine {
  @override
  String get name => 'Panadol';

  @override
  List<DoseTime> get doseTimes => const <DoseTime>[
    DoseTime(8, 0),
    DoseTime(20, 30),
  ];
}

void main() {
  for (final secondTaken in <bool>[true, false]) {
    testWidgets('the clock takes the second one: $secondTaken', (tester) async {
      final calls = <Map<Object?, Object?>>[];
      final messenger = tester.binding.defaultBinaryMessenger
        ..setMockMethodCallHandler(_channel, (call) async {
          calls.add(call.arguments as Map<Object?, Object?>);
          return calls.length == 1 || secondTaken;
        });
      addTearDown(() => messenger.setMockMethodCallHandler(_channel, null));
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: Scaffold(body: PharmacyClockButton(medicine: _TwoTimes())),
        ),
      );
      await tester.tap(find.text('Add to phone clock'));
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(calls.map((c) => (c['hour'], c['minute'])), <Object>[
        (8, 0),
        (20, 30),
      ]);
      expect(calls.first['days'], <int>[1, 2, 3, 4, 5, 6, 7]);
      expect(
        find.text('The times were sent to the Clock app.'),
        secondTaken ? findsOneWidget : findsNothing,
      );
    });
  }
}
