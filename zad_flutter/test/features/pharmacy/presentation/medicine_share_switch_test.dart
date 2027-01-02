import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/pharmacy/presentation/medicine_share_switch.dart';
import 'package:zad/shared/pharmacy/data/medicine_scan_remote.dart';

class _Remote extends Fake implements MedicineScanRemote {
  final List<bool> saved = [];

  @override
  Future<MedicineScanState> state() async =>
      (allowed: true, consented: true, crowdShare: false);

  @override
  Future<bool> setCrowdShare({required bool on}) async {
    saved.add(on);
    return on;
  }
}

void main() {
  late ZadL10n l;
  setUpAll(() async => l = await ZadL10n.delegate.load(const Locale('ar')));

  testWidgets('turning the switch on saves the share', (tester) async {
    final remote = _Remote();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [medicineScanRemoteProvider.overrideWithValue(remote)],
        child: const MaterialApp(
          locale: Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: Scaffold(body: MedicineShareSwitch()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(l.msShareTitle), findsOneWidget);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(remote.saved, <bool>[true]);
    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
  });
}
