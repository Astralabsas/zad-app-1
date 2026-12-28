// The maintenance world: the next due task in the state line, every task a
// row with its bar, mark-done and delete, the trusted technicians one tap
// away, and an empty state with the docked add still reachable.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/maintenance/presentation/cars_card.dart';
import 'package:zad/features/maintenance/presentation/maintenance_screen.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/ads/presentation/inline_ad.dart';
import 'package:zad/shared/market/application/shown_currency.dart';

import '../../support/ad_slot.dart';
import '../../support/fonts.dart';
import '../../support/quiet_household.dart';

final DateTime _today = DateTime(2026, 11, 20);

final List<Map<String, dynamic>> _rows = <Map<String, dynamic>>[
  <String, dynamic>{
    'id': 'a',
    'name': 'فلتر المية',
    'category': 'فلتر مياه',
    'last_service_date': '2026-08-16',
    'service_interval_days': 90,
  },
  <String, dynamic>{
    'id': 'b',
    'name': 'صيانة التكييف',
    'category': 'تكييف',
    'last_service_date': '2026-10-10',
    'service_interval_days': 90,
    'warranty_expiry_date': '2026-12-05',
  },
  <String, dynamic>{
    'id': 'c',
    'name': 'زيت العربية',
    'category': 'سيارة',
    'last_service_date': '2026-11-01',
    'service_interval_days': 180,
  },
];

Widget _app(
  List<Map<String, dynamic>> rows, {
  VoidCallback? onAdd,
  VoidCallback? onTechnicians,
  void Function(String)? onServiced,
  void Function(String)? onDelete,
  bool ads = false,
}) => ProviderScope(
  overrides: [...quietOrbOverrides, adsAllowedProvider.overrideWithValue(ads)],
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ZadTheme.light(),
    locale: const Locale('ar'),
    supportedLocales: ZadL10n.supportedLocales,
    localizationsDelegates: ZadL10n.localizationsDelegates,
    home: Scaffold(
      body: MaintenanceWorld(
        rows: rows,
        loading: false,
        today: _today,
        onRefresh: () async {},
        onAdd: onAdd ?? () {},
        onTechnicians: onTechnicians ?? () {},
        onServiced: onServiced ?? (_) {},
        onDelete: onDelete ?? (_) {},
      ),
    ),
  ),
);

Future<void> _open(WidgetTester tester, Widget app, {double h = 2400}) async {
  tester.view
    ..physicalSize = Size(860, h)
    ..devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  await tester.pumpWidget(app);
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  testWidgets('the overdue task leads the state line; rows act', (
    tester,
  ) async {
    String? serviced;
    String? deleted;
    var techs = 0;
    var added = 0;
    await _open(
      tester,
      _app(
        _rows,
        onAdd: () => added++,
        onTechnicians: () => techs++,
        onServiced: (id) => serviced = id,
        onDelete: (id) => deleted = id,
      ),
    );
    // The page's title, and its own mark in the strip of its neighbours.
    expect(find.text('الصيانة'), findsNWidgets(2));
    expect(find.text('فلتر المية متأخر 6 يوم'), findsOneWidget);
    expect(find.text('3 أجهزة'), findsOneWidget);
    expect(find.text('1 جهاز متأخر عن موعد الصيانة'), findsOneWidget);
    await tester.tap(find.text('الصيانة اتعملت النهارده').first);
    expect(serviced, 'a');
    await tester.tap(find.byTooltip('حذف').first);
    expect(deleted, 'a');
    await tester.tap(find.text('فنيين بثق فيهم'));
    expect(techs, 1);
    await tester.tap(find.byTooltip('إضافة جهاز'));
    expect(added, 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('an empty list has a real empty state and the add button', (
    tester,
  ) async {
    var added = 0;
    await _open(
      tester,
      _app(const <Map<String, dynamic>>[], onAdd: () => added++),
    );
    expect(find.text('مفيش جهاز متسجل لسه'), findsOneWidget);
    expect(find.text('لسه مفيش أجهزة متسجلة'), findsOneWidget);
    await tester.tap(find.byTooltip('إضافة جهاز'));
    expect(added, 1);
    await tester.pumpWidget(const SizedBox());
  });

  for (final allowed in <bool>[true, false]) {
    testWidgets('one ad slot under the list (ads: $allowed)', (tester) async {
      await _open(tester, _app(_rows, ads: allowed));
      expectOneAdSlot(allowed: allowed);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('no ad under the empty state', (tester) async {
    await _open(tester, _app(const <Map<String, dynamic>>[], ads: true));
    expect(find.byType(ZadInlineAd), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('car category opens add-a-car flow; appliance dates use picker', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(860, 2400)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    (String, Map<String, dynamic>)? carWrite;
    Map<String, dynamic>? savedAppliance;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [shownCurrencyProvider.overrideWithValue('ج.م')],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  savedAppliance = await showMaintenanceAddDialog(
                    context,
                    today: _today,
                    onAddCar: ({initialName}) => showAddCarDialog(
                      context,
                      (kind, payload) => carWrite = (kind, payload),
                      initialName: initialName,
                    ),
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );

    // Choosing «سيارة» hands off to the add-a-car dialog instead of saving an
    // appliance row.
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final carChip = find.widgetWithText(
      FilterChip,
      zadL10nArabic.maintCat('car'),
    );
    await tester.ensureVisible(carChip);
    await tester.tap(carChip);
    await tester.pumpAndSettle();
    expect(find.text(zadL10nArabic.carAdd), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'تويوتا');
    await tester.tap(find.text(zadL10nArabic.carSave));
    await tester.pumpAndSettle();
    expect(savedAppliance, isNull);
    expect(carWrite?.$1, 'maintenance.added');
    expect(carWrite?.$2['is_car'], isTrue);
    expect(carWrite?.$2['name'], 'تويوتا');

    // Appliance purchase & warranty dates use DatePickerDialog -> YYYY-MM-DD.
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'سخان');
    await tester.tap(find.text(zadL10nArabic.maintBought));
    await tester.pumpAndSettle();
    var pickerCtx = tester.element(find.byType(DatePickerDialog));
    await tester.tap(
      find.descendant(
        of: find.byType(DatePickerDialog),
        matching: find.text(MaterialLocalizations.of(pickerCtx).okButtonLabel),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(zadL10nArabic.maintWarrantyDate));
    await tester.pumpAndSettle();
    pickerCtx = tester.element(find.byType(DatePickerDialog));
    await tester.tap(
      find.descendant(
        of: find.byType(DatePickerDialog),
        matching: find.text(MaterialLocalizations.of(pickerCtx).okButtonLabel),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(zadL10nArabic.commonSave));
    await tester.pumpAndSettle();
    expect(savedAppliance?['purchase_date'], '2026-11-20');
    expect(savedAppliance?['warranty_expiry_date'], '2027-11-20');
  });

  testWidgets('screenshot: the maintenance world', (tester) async {
    await loadZadFonts();
    await _open(tester, _app(_rows), h: 1864);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../../../build/screens/world_maint.png'),
    );
    await tester.pumpWidget(const SizedBox());
  }, skip: Platform.environment['ZAD_SCREENS'] != '1');
}
