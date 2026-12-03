// Play's prominent disclosure: the system prompt is asked only after an
// explicit yes, and a no asks nothing (not even the settings page).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/home/presentation/essential_permissions.dart';
import 'package:zad/shared/bank/application/bank_access_controller.dart';
import 'package:zad/shared/places/data/background_location.dart';

class _Bank extends BankAccessController {
  @override
  BankAccessState build() => const BankAccessState(granted: true, pending: 0);
}

class _Always implements BackgroundLocationAccess {
  int asked = 0;
  int settings = 0;

  @override
  Future<bool> granted() async => false;
  @override
  Future<bool> request() async {
    asked++;
    return true;
  }

  @override
  Future<void> openSettings() async => settings++;
}

void main() {
  late _Always always;

  Future<void> tapEnable(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(860, 1864)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    always = _Always();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          bankAccessControllerProvider.overrideWith(_Bank.new),
          backgroundLocationProvider.overrideWithValue(always),
          missingPermissionsProvider.overrideWith(
            (ref) async => <EssentialPermission>[
              EssentialPermission.locationAlways,
            ],
          ),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          home: const Scaffold(body: PermissionsSheet()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('فعّل'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('في الخلفية، حتى والتطبيق مقفول'),
      findsOneWidget,
    );
    expect(find.textContaining('مين بيوصله'), findsOneWidget);
    expect(always.asked, 0);
  }

  testWidgets('accept: the system is asked', (tester) async {
    await tapEnable(tester);
    await tester.tap(find.text('موافق'));
    await tester.pumpAndSettle();
    expect(always.asked, 1);
  });

  testWidgets('decline: no prompt and no settings page', (tester) async {
    await tapEnable(tester);
    await tester.tap(find.text('مش موافق'));
    await tester.pumpAndSettle();
    expect(always.asked, 0);
    expect(always.settings, 0);
  });
}
