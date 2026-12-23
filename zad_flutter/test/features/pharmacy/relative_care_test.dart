// Relatives without the app: the head picks who gets the reminders, the one
// picked answers, and an alarm says whose medicine it is.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/pharmacy/presentation/relative_care_strip.dart';
import 'package:zad/shared/alerts/application/local_reminders.dart';
import 'package:zad/shared/pharmacy/application/pharmacy_controller.dart';
import 'package:zad/shared/pharmacy/data/relatives_repository.dart';
import 'package:zad/shared/pharmacy/domain/medicine.dart';

class _NoMedicines extends PharmacyController {
  @override
  PharmacyView build() => const PharmacyView();
}

void main() {
  final calls = <(String, Map<String, dynamic>)>[];

  Future<void> pump(WidgetTester tester, Map<String, dynamic> view) async {
    calls.clear();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          pharmacyControllerProvider.overrideWith(_NoMedicines.new),
          relativesRepositoryProvider.overrideWithValue(
            RelativesRepository((fn, params) async {
              if (fn == 'zad_view_relatives') return view;
              calls.add((fn, params));
              return <String, dynamic>{'ok': true};
            }),
          ),
        ],
        child: const MaterialApp(
          locale: Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(child: RelativeCareStrip()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the head picks one adult for a relative', (tester) async {
    await pump(tester, <String, dynamic>{
      'ok': true,
      'can_assign': true,
      'adults': <dynamic>[
        <String, dynamic>{'user_id': 'u2', 'name': 'منى'},
      ],
      'people': <dynamic>[
        <String, dynamic>{'person': 'تيتا'},
      ],
      'requests': <dynamic>[],
    });
    expect(find.text('أدوية تيتا'), findsOneWidget);
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('منى').last);
    await tester.pumpAndSettle();
    expect(calls.single.$1, 'zad_relative_set_responsible');
    expect(calls.single.$2, <String, dynamic>{
      'p_person': 'تيتا',
      'p_responsible': 'u2',
    });
  });

  testWidgets('the one picked accepts', (tester) async {
    await pump(tester, <String, dynamic>{
      'ok': true,
      'requests': <dynamic>[
        <String, dynamic>{
          'owner_id': 'u1',
          'owner_name': 'بابا',
          'person': 'تيتا',
          'status': 'pending',
        },
      ],
    });
    await tester.tap(find.text('أوافق'));
    await tester.pumpAndSettle();
    expect(calls.single.$2, <String, dynamic>{
      'p_owner': 'u1',
      'p_person': 'تيتا',
      'p_accept': true,
    });
  });

  testWidgets('a refusal from the server shows nothing', (tester) async {
    await pump(tester, <String, dynamic>{
      'ok': false,
      'reason': 'minor_no_access',
    });
    expect(find.byType(Text), findsNothing);
  });

  test('a dose alarm says whose medicine it is', () {
    Medicine medicine(String? person) => Medicine.fromJson(<String, dynamic>{
      'id': 'm',
      'name': 'Concor',
      'for_person': person,
    });
    expect(
      doseAlarmBody(medicine('تيتا'), zadL10nArabic),
      'تيتا: حان موعد جرعة Concor',
    );
    expect(
      doseAlarmBody(medicine(null), zadL10nArabic),
      'حان موعد جرعة Concor',
    );
  });
}
