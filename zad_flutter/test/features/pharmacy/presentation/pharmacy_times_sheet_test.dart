import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_times_sheet.dart';
import 'package:zad/shared/pharmacy/application/pharmacy_controller.dart';
import 'package:zad/shared/pharmacy/domain/medicine.dart';

class _Pharmacy extends PharmacyController {
  final saved = <(String, List<String>)>[];

  @override
  PharmacyView build() => const PharmacyView();

  @override
  Future<void> setDoseTimes(Medicine medicine, Iterable<String> times) async {
    saved.add((medicine.id, times.toList()));
  }
}

void main() {
  late ZadL10n l;
  setUpAll(() async => l = await ZadL10n.delegate.load(const Locale('ar')));

  const medicine = Medicine(id: 'm1', userId: 'u1', name: 'بانادول');

  Future<_Pharmacy> pump(WidgetTester tester) async {
    final container = ProviderContainer(
      overrides: [pharmacyControllerProvider.overrideWith(_Pharmacy.new)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => showDoseTimesSheet(context, medicine),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final pharmacy =
        container.read(pharmacyControllerProvider.notifier) as _Pharmacy;
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return pharmacy;
  }

  testWidgets('save stays off until a dose time is picked', (tester) async {
    final pharmacy = await pump(tester);
    await tester.tap(find.text(l.phSaveTimes));
    await tester.pumpAndSettle();
    expect(pharmacy.saved, isEmpty);
    expect(find.text(l.phSaveTimes), findsOneWidget);
  });

  testWidgets('a picked preset time is saved for this medicine', (
    tester,
  ) async {
    final pharmacy = await pump(tester);
    await tester.tap(find.text(l.phPresetMorning));
    await tester.pump();
    await tester.tap(find.text(l.phSaveTimes));
    await tester.pumpAndSettle();
    expect(pharmacy.saved.single.$1, 'm1');
    expect(pharmacy.saved.single.$2, ['08:00']);
    expect(find.text(l.phSaveTimes), findsNothing);
  });
}
