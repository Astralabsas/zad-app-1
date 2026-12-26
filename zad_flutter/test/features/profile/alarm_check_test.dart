// «جرّب المنبّه» with the alarm volume at zero says so.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/profile/presentation/alarm_check.dart';
import 'package:zad/shared/alerts/application/local_reminders.dart';

class _Reminders implements LocalReminders {
  @override
  Future<bool> ringTest() async => true;

  @override
  Future<bool> canScheduleExact() async => true;

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  for (final (volume, muted) in <(int, bool)>[(0, true), (5, false)]) {
    testWidgets('alarm volume $volume', (tester) async {
      const channel = MethodChannel('zad/ringtone');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (call) async => call.method == 'alarmVolume' ? volume : null,
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [localRemindersProvider.overrideWithValue(_Reminders())],
          child: const MaterialApp(
            locale: Locale('en'),
            localizationsDelegates: ZadL10n.localizationsDelegates,
            supportedLocales: ZadL10n.supportedLocales,
            home: Scaffold(body: AlarmCheck()),
          ),
        ),
      );
      final l = tester.element(find.byType(AlarmCheck)).l10n;
      await tester.tap(find.text(l.alarmTestCta));
      await tester.pumpAndSettle();
      expect(find.text(muted ? l.alarmTestMuted : l.alarmTestSoon), findsOne);
    });
  }
}
