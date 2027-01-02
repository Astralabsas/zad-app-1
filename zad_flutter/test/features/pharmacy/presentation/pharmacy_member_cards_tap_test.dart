// «خدها» and «تعديل» on the rows of a relative with no account: the dose and
// the edit go to the customer's own pharmacy.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_family_state.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_member_cards.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/market/application/shown_currency.dart';
import 'package:zad/shared/pharmacy/application/pharmacy_controller.dart';
import 'package:zad/shared/pharmacy/data/pharmacy_repository.dart';
import 'package:zad/shared/pharmacy/domain/dose_slot.dart';
import 'package:zad/shared/pharmacy/domain/medicine.dart';

import '../../../support/fonts.dart';
import '../../../support/quiet_household.dart';
import '../../../support/tap_app.dart';

final DateTime _now = DateTime.utc(2026, 9, 25, 9);

const FamilyMember _mony = FamilyMember(
  id: 'm3',
  userId: '',
  role: FamilyRole.member,
  alias: 'موني',
);

final Medicine _med = Medicine.fromJson(<String, dynamic>{
  'id': 'k1',
  'user_id': 'me',
  'name': 'شراب',
  'daily_dose_count': 1,
  'dose_times': '10:00',
  'remaining_quantity': 12,
  'unit': 'قرص',
});

class _Repo extends Fake implements PharmacyRepository {
  final List<Medicine> updated = <Medicine>[];
  final List<(String, int)> counted = <(String, int)>[];

  @override
  Future<Medicine> update(Medicine medicine) async {
    updated.add(medicine);
    return medicine;
  }

  @override
  Future<void> confirmQuantity(String medicineId, int quantity) async =>
      counted.add((medicineId, quantity));
}

void main() {
  setUpAll(() async {
    tz_data.initializeTimeZones();
    await loadZadFonts();
    await initializeDateFormatting('ar');
  });
  final l = lookupZadL10n(const Locale('ar'));

  testWidgets('«خدها» takes the dose and marks it', (tester) async {
    final pharmacy = QuietPharmacy();
    final slot = DoseSlot(
      medicine: _med,
      time: _med.doseTimes.single,
      scheduledAt: DateTime.utc(2026, 9, 25, 7),
    );
    await pumpTapApp(
      tester,
      Scaffold(
        body: MemberDoseRow(
          slot: slot,
          member: _mony,
          head: true,
          taken: false,
          now: _now,
          knowsPast: false,
        ),
      ),
      overrides: [
        accountTimeZoneProvider.overrideWithValue('Africa/Cairo'),
        pharmacyControllerProvider.overrideWith(() => pharmacy),
        familyPharmacyItemsProvider.overrideWith(
          (ref) async => const <Medicine>[],
        ),
        memberDoseRecordsProvider('me')
            .overrideWith((ref) async => <String, List<DateTime>>{}),
      ],
    );
    await tester.tap(find.text(l.phTakeFor));
    await tester.pump();
    expect(pharmacy.taken, <DoseSlot>[slot]);
  });

  testWidgets('editing writes the medicine and its count', (tester) async {
    final repo = _Repo();
    await pumpTapApp(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          child: MemberMedicineCard(
            medicine: _med,
            member: _mony,
            head: true,
            slots: const <DoseSlot>[],
            now: _now,
            zone: 'Africa/Cairo',
            knowsPast: false,
          ),
        ),
      ),
      overrides: [
        shownCurrencyProvider.overrideWithValue(''),
        accountTimeZoneProvider.overrideWithValue('Africa/Cairo'),
        pharmacyRepositoryProvider.overrideWithValue(repo),
        pharmacyControllerProvider.overrideWith(QuietPharmacy.new),
        familyPharmacyItemsProvider.overrideWith(
          (ref) async => const <Medicine>[],
        ),
      ],
    );
    await tester.tap(find.byTooltip(l.phEdit));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, l.phFieldQty), '30');
    await tester.pump();
    await tester.ensureVisible(find.text(l.phSave));
    await tester.tap(find.text(l.phSave));
    await tester.pumpAndSettle();
    expect(repo.updated.single.id, 'k1');
    expect(repo.updated.single.name, 'شراب');
    expect(repo.counted, <(String, int)>[('k1', 30)]);
    expect(find.text(l.phSave), findsNothing);
  });
}
