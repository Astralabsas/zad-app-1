// The member tabs, and the head's buttons for a relative with no account:
// those go to the customer's own store, not the family server functions.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_family.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_family_state.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/market/application/shown_currency.dart';
import 'package:zad/shared/pharmacy/application/pharmacy_controller.dart';
import 'package:zad/shared/pharmacy/domain/medicine.dart';

import '../../../support/fonts.dart';
import '../../../support/quiet_household.dart';
import '../../../support/tap_app.dart';

const FamilyMember _mony = FamilyMember(
  id: 'm3',
  userId: '',
  role: FamilyRole.member,
  alias: 'موني',
);

class _Pharmacy extends QuietPharmacy {
  new(super.view);
  final List<String> added = <String>[];

  @override
  Future<void> add({
    required String name,
    required int quantity,
    required String unit,
    required int? dailyDoseCount,
    String? doseTimes,
    DateTime? expiryDate,
    double price = 0,
    String? activeIngredient,
    String? dosage,
    String? category,
    bool isRecurring = false,
    String? familyMemberId,
    String? forPerson,
  }) async => added.add('$name:$quantity:$familyMemberId:$forPerson');
}

void main() {
  setUpAll(() async {
    tz_data.initializeTimeZones();
    await loadZadFonts();
    await initializeDateFormatting('ar');
  });
  final l = lookupZadL10n(const Locale('ar'));

  testWidgets('a tab selects that member, «أنا» goes back', (tester) async {
    await pumpTapApp(
      tester,
      const Scaffold(body: FamilyTabs()),
      overrides: [
        pharmacyOtherMembersProvider.overrideWithValue(const <FamilyMember>[
          _mony,
        ]),
      ],
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(FamilyTabs)),
    );
    await tester.tap(find.text('موني'));
    await tester.pump();
    expect(container.read(pharmacySelectedMemberProvider), 'member:m3');
    await tester.tap(find.text(l.phTabMe));
    await tester.pump();
    expect(container.read(pharmacySelectedMemberProvider), isNull);
  });

  testWidgets('adding for a relative without an account saves it as theirs', (
    tester,
  ) async {
    final pharmacy = _Pharmacy(const PharmacyView());
    await pumpTapApp(
      tester,
      const Scaffold(
        body: SingleChildScrollView(child: FamilyMemberSection(member: _mony)),
      ),
      overrides: [
        ...quietOrbOverrides,
        nowProvider.overrideWithValue(() => DateTime.utc(2026, 9, 25, 9)),
        accountTimeZoneProvider.overrideWithValue('Africa/Cairo'),
        shownCurrencyProvider.overrideWithValue(''),
        isFamilyHeadProvider.overrideWithValue(false),
        pharmacyControllerProvider.overrideWith(() => pharmacy),
        familyPharmacyItemsProvider.overrideWith(
          (ref) async => const <Medicine>[],
        ),
      ],
    );
    await tester.tap(find.text(l.phAddFor('موني')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, l.phFieldName),
      'شراب',
    );
    await tester.enterText(find.widgetWithText(TextField, l.phFieldQty), '7');
    await tester.pump();
    await tester.ensureVisible(find.text(l.phSave));
    await tester.tap(find.text(l.phSave));
    await tester.pumpAndSettle();
    expect(pharmacy.added, <String>['شراب:7:m3:موني']);
    expect(find.text(l.phSave), findsNothing);
  });
}
