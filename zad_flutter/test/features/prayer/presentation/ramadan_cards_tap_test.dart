// The fasting cards' buttons: open the pharmacy, set or adopt the household's
// suhoor time, and say when you sleep.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/prayer/presentation/ramadan_cards.dart';
import 'package:zad/shared/alerts/application/local_reminders.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/navigation/destinations.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/pharmacy/data/pharmacy_repository.dart';
import 'package:zad/shared/pharmacy/domain/medicine.dart';
import 'package:zad/shared/prayer/data/suhoor_repository.dart';

import '../../../support/fonts.dart';
import '../../../support/quiet_household.dart';
import '../../../support/tap_app.dart';

class _Family extends FamilyController {
  @override
  FamilyView build() => const FamilyView(
    status: InFamily(
      Family(id: 'f', inviteCode: 'Z', members: <FamilyMember>[]),
    ),
    userId: 'me',
  );
}

class _Suhoor extends Fake implements SuhoorRepository {
  final List<String> calls = <String>[];

  @override
  int? cachedHouseholdTime() => null;

  @override
  Future<int?> refreshHouseholdTime() async => null;

  @override
  Future<SuhoorFit?> fit(DateTime day, int fajr) async =>
      suhoorFitFrom(<String, dynamic>{'ok': true, 'suggested': '03:30'});

  @override
  Future<void> setHouseholdTime(int minutes) async =>
      calls.add('time:$minutes');

  @override
  Future<({int bed, int wake})?> sleepWindow() async => null;

  @override
  Future<int?> firstBusy(
    DateTime day, {
    required String? memberId,
    required DateTime Function(DateTime) localOf,
  }) async => null;

  @override
  Future<bool> saveSleepWindow(int bed, int wake) async {
    calls.add('sleep:$bed:$wake');
    return false;
  }
}

class _Reminders extends QuietReminders {
  new(super._ref);
  static int synced = 0;

  @override
  Future<void> syncPrayer() async => synced++;
}

class _Meds extends Fake implements PharmacyRepository {
  @override
  List<Medicine> cached() => <Medicine>[
    Medicine.fromJson(<String, dynamic>{
      'id': 'k1',
      'name': 'كونكور',
      'daily_dose_count': 1,
      'dose_times': '12:00',
      'remaining_quantity': 10,
    }),
  ];
}

void main() {
  setUpAll(() async {
    tz_data.initializeTimeZones();
    await loadZadFonts();
  });
  final l = lookupZadL10n(const Locale('ar'));

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets('a dose in the fast opens the pharmacy', (tester) async {
    final opened = <HouseholdSection>[];
    ZadScreens.showHouseholdSection = (_, s) async => opened.add(s);
    await pumpTapApp(
      tester,
      Scaffold(
        body: FastingDoseCard(
          fajr: DateTime(2026, 2, 20, 5),
          maghrib: DateTime(2026, 2, 20, 18),
        ),
      ),
      overrides: [pharmacyRepositoryProvider.overrideWithValue(_Meds())],
    );
    await tap(tester, find.text(l.rmOpenPharmacy));
    expect(opened, <HouseholdSection>[HouseholdSection.pharmacy]);
  });

  Future<_Suhoor> pumpSuhoor(WidgetTester tester) async {
    final repo = _Suhoor();
    await pumpTapApp(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          child: SuhoorCards(
            fajr: tz.TZDateTime(tz.getLocation('Africa/Cairo'), 2026, 2, 20, 5),
          ),
        ),
      ),
      overrides: [
        suhoorRepositoryProvider.overrideWithValue(repo),
        familyControllerProvider.overrideWith(_Family.new),
        isChildRoleProvider.overrideWithValue(false),
        localRemindersProvider.overrideWith(_Reminders.new),
      ],
    );
    return repo;
  }

  testWidgets('adopting the suggestion saves it and re-arms the reminders', (
    tester,
  ) async {
    final before = _Reminders.synced;
    final repo = await pumpSuhoor(tester);
    await tap(tester, find.text(l.rmFamilyUse));
    expect(repo.calls, <String>['time:210']);
    expect(_Reminders.synced, before + 1);
    expect(find.text(l.rmFamilyUse), findsNothing);
  });

  testWidgets('choosing a time saves what the picker shows', (tester) async {
    final repo = await pumpSuhoor(tester);
    final m = MaterialLocalizations.of(
      tester.element(find.byType(SuhoorCards)),
    );
    await tap(tester, find.text(l.rmFamilySet));
    await tap(tester, find.text(m.cancelButtonLabel));
    expect(repo.calls, isEmpty);
    await tap(tester, find.text(l.rmFamilySet));
    await tap(tester, find.text(m.okButtonLabel));
    expect(repo.calls, <String>['time:210']);
  });

  testWidgets('the sleep plan asks bed then wake, and says a refused range', (
    tester,
  ) async {
    final repo = await pumpSuhoor(tester);
    final m = MaterialLocalizations.of(
      tester.element(find.byType(SuhoorCards)),
    );
    await tap(tester, find.text(l.rmPlanSet));
    await tap(tester, find.text(m.okButtonLabel));
    await tap(tester, find.text(m.okButtonLabel));
    expect(repo.calls, <String>['sleep:${23 * 60}:${7 * 60}']);
    expect(find.text(l.rmSleepRange), findsOneWidget);
  });
}
