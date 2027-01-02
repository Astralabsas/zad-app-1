// The form's pieces: time chips edit the list in place and ask for a rebuild,
// the two pickers add only what was confirmed, the unit chips report the unit.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_form_parts.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_logic.dart';
import 'package:zad/shared/pharmacy/presentation/medicine_unit_label.dart';

import '../../../support/fonts.dart';
import '../../../support/tap_app.dart';

void main() {
  setUpAll(() async {
    await loadZadFonts();
    await initializeDateFormatting('ar');
  });
  final l = lookupZadL10n(const Locale('ar'));

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets('time chips: a preset on and off, a custom time added and '
      'removed', (tester) async {
    final times = <String>[];
    var changes = 0;
    await pumpTapApp(
      tester,
      Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) => DoseTimeChips(
            times: times,
            onChanged: () => setState(() => changes++),
          ),
        ),
      ),
    );
    final preset = find.widgetWithText(
      FilterChip,
      kDoseTimePresets.first.$2(l),
    );
    await tap(tester, preset);
    expect(times, <String>[kDoseTimePresets.first.$1]);
    await tap(tester, preset);
    expect(times, isEmpty);

    final ok = MaterialLocalizations.of(
      tester.element(find.byType(DoseTimeChips)),
    );
    await tap(tester, find.widgetWithText(ActionChip, l.phAddTime));
    await tap(tester, find.text(ok.cancelButtonLabel));
    expect(times, isEmpty);
    // The picker opens on 09:00, which is not a preset.
    expect(kDoseTimePresets.any((p) => p.$1 == '09:00'), isFalse);
    await tap(tester, find.widgetWithText(ActionChip, l.phAddTime));
    await tap(tester, find.text(ok.okButtonLabel));
    expect(times, <String>['09:00']);

    await tap(
      tester,
      find.descendant(
        of: find.widgetWithText(InputChip, '09:00'),
        matching: find.byIcon(Icons.clear),
      ),
    );
    expect(times, isEmpty);
    expect(changes, 4);
  });

  testWidgets('a unit chip reports the unit', (tester) async {
    final picked = <String>[];
    await pumpTapApp(
      tester,
      Scaffold(
        body: UnitChips(unit: kMedicineUnits.first, onPick: picked.add),
      ),
    );
    final other = kMedicineUnits[1];
    await tap(
      tester,
      find.widgetWithText(ChoiceChip, medicineUnitLabel(l, other)),
    );
    expect(picked, <String>[other]);
  });

  testWidgets('the expiry button picks a date, cancel picks nothing', (
    tester,
  ) async {
    final picked = <DateTime>[];
    await pumpTapApp(
      tester,
      Scaffold(body: ExpiryButton(expiry: null, onPick: picked.add)),
    );
    final m = MaterialLocalizations.of(
      tester.element(find.byType(ExpiryButton)),
    );
    await tap(tester, find.text(l.phPickExpiry));
    await tap(tester, find.text(m.cancelButtonLabel));
    expect(picked, isEmpty);
    await tap(tester, find.text(l.phPickExpiry));
    await tap(tester, find.text(m.okButtonLabel));
    final due = DateTime.now().add(const Duration(days: 365));
    expect(picked, <DateTime>[DateTime.utc(due.year, due.month, due.day)]);
  });

  testWidgets('the quantity field follows the form direction, not LTR', (
    tester,
  ) async {
    final qty = TextEditingController(text: '20');
    await pumpTapApp(
      tester,
      Scaffold(
        body: StockFields(
          quantity: qty,
          daily: TextEditingController(),
          unit: kMedicineUnits.first,
          onUnit: (_) {},
          onChanged: () {},
        ),
      ),
    );
    final field = find.byWidgetPredicate(
      (w) => w is TextField && w.controller == qty,
    );
    expect(tester.widget<TextField>(field).textDirection, isNull);
    expect(
      Directionality.of(
        tester.element(
          find.descendant(of: field, matching: find.byType(EditableText)),
        ),
      ),
      TextDirection.rtl,
    );
  });
}
