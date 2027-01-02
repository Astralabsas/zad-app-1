import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_alarm_hint.dart';
import 'package:zad/shared/alerts/application/local_reminders.dart';

class _Reminders extends Fake implements LocalReminders {
  int exactRequests = 0;

  @override
  Future<void> requestExact() async => exactRequests++;
}

void main() {
  late ZadL10n l;
  setUpAll(() async => l = await ZadL10n.delegate.load(const Locale('ar')));

  testWidgets('the hint asks Android for exact alarms', (tester) async {
    final reminders = _Reminders();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          exactAlarmGrantedProvider.overrideWith((ref) async => false),
          localRemindersProvider.overrideWithValue(reminders),
        ],
        child: const MaterialApp(
          locale: Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: Scaffold(body: ExactAlarmHint(hasScheduledDoses: true)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(l.phAlarmHint), findsOneWidget);

    await tester.tap(find.text(l.phAlarmHint));
    await tester.pumpAndSettle();
    expect(reminders.exactRequests, 1);
  });
}
