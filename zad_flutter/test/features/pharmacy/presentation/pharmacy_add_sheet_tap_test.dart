// The medicine form: «حفظ» stays off until there is a name and a count, then
// hands over exactly what was picked; a refusal is said and the form stays.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/pharmacy/presentation/medicine_draft.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_add_sheet.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_extras.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_family_state.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_form_openers.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_logic.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/market/application/shown_currency.dart';
import 'package:zad/shared/pharmacy/application/pharmacy_controller.dart';
import 'package:zad/shared/pharmacy/data/relatives_repository.dart';
import 'package:zad/shared/pharmacy/domain/medicine.dart';

import '../../../support/fonts.dart';
import '../../../support/quiet_household.dart';
import '../../../support/tap_app.dart';

void main() {
  setUpAll(loadZadFonts);
  final l = lookupZadL10n(const Locale('ar'));

  Future<void> open(
    WidgetTester tester,
    MedicineDraftSave onSave, {
    bool own = true,
  }) async {
    await pumpTapApp(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () =>
                showMedicineFormSheet(context, own: own, onSave: onSave),
            child: const Text('open'),
          ),
        ),
      ),
      overrides: [
        shownCurrencyProvider.overrideWithValue('ج.م'),
        familyControllerProvider.overrideWith(QuietFamily.new),
        pharmacyControllerProvider.overrideWith(
          () => QuietPharmacy(
            PharmacyView(
              medicines: <Medicine>[
                Medicine.fromJson(<String, dynamic>{
                  'id': 'k1',
                  'name': 'كونكور',
                  'for_person': 'ماما',
                }),
              ],
            ),
          ),
        ),
        relativesViewProvider.overrideWith(
          (ref) async => const RelativesView(),
        ),
        pharmacyOtherMembersProvider.overrideWithValue(const <FamilyMember>[]),
      ],
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byType(MedicineFormSheet), findsOneWidget);
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String label, String words) async {
    final field = find.widgetWithText(TextField, label);
    await tester.ensureVisible(field);
    await tester.enterText(field, words);
    await tester.pump();
  }

  Finder save() => find.widgetWithText(FilledButton, l.phSave);

  testWidgets('saving hands over the name, whom, times and extras', (
    tester,
  ) async {
    final drafts = <MedicineDraft>[];
    await open(tester, (d) async {
      drafts.add(d);
      return null;
    });
    expect(tester.widget<FilledButton>(save()).onPressed, isNull);
    await type(tester, l.phFieldName, 'بنادول');
    await type(tester, l.phFieldQty, '20');
    await tap(tester, find.widgetWithText(ChoiceChip, 'ماما'));
    await tap(
      tester,
      find.widgetWithText(FilterChip, kDoseTimePresets.first.$2(l)),
    );
    expect(find.byType(PharmacyExtras), findsNothing);
    await tap(tester, find.text(l.phMoreDetails));
    expect(find.byType(PharmacyExtras), findsOneWidget);
    await tap(tester, find.text(l.phChronic));
    await tap(
      tester,
      find.widgetWithText(ChoiceChip, kMedicineCategories.last),
    );
    await tap(tester, find.text(l.phMoreDetails));
    expect(find.byType(PharmacyExtras), findsNothing);
    await tap(tester, save());

    final d = drafts.single;
    expect(d.name, 'بنادول');
    expect(d.quantity, 20);
    expect(d.forPerson, 'ماما');
    expect(d.doseTimes, kDoseTimePresets.first.$1);
    expect(d.dailyDoseCount, 1);
    expect(d.recurring, isTrue);
    expect(d.category, kMedicineCategories.last);
    expect(find.text(l.phSave), findsNothing, reason: 'the sheet closed');
  });

  testWidgets('«أنا» clears the name picked for someone else', (tester) async {
    final drafts = <MedicineDraft>[];
    await open(tester, (d) async {
      drafts.add(d);
      return null;
    });
    await type(tester, l.phFieldName, 'بنادول');
    await type(tester, l.phFieldQty, '1');
    await tap(tester, find.widgetWithText(ChoiceChip, 'ماما'));
    await tap(tester, find.widgetWithText(ChoiceChip, l.phTabMe));
    await tap(tester, save());
    expect(drafts.single.forPerson, isNull);
  });

  testWidgets('a refusal is said and the form stays open', (tester) async {
    await open(tester, (d) async => 'not_family_head', own: false);
    await type(tester, l.phFieldName, 'بنادول');
    await type(tester, l.phFieldQty, '5');
    await tap(tester, save());
    expect(find.text(l.phErrNotHead), findsOneWidget);
    expect(save(), findsOneWidget);
  });
}
