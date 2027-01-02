import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/onboarding/presentation/discovery.dart';
import 'package:zad/shared/worlds/zad_world.dart';

void main() {
  late ZadL10n l;
  setUpAll(() async => l = await ZadL10n.delegate.load(const Locale('ar')));

  Future<void> pumpOpener(
    WidgetTester tester,
    Future<void> Function(BuildContext context) open,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [isChildRoleProvider.overrideWithValue(false)],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => open(context),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('tapping an example in «أقدر أعمل إيه؟» returns that example', (
    tester,
  ) async {
    String? picked;
    await pumpOpener(tester, (context) async {
      picked = await showWhatCanI(context);
    });
    await tester.tap(find.text(l.discExampleMedicine));
    await tester.pumpAndSettle();
    expect(picked, l.discExampleMedicine);
    expect(find.text(l.discWhatCanI), findsNothing);
  });

  testWidgets('the full-terms link in «بيتك أمانة» opens the terms screen', (
    tester,
  ) async {
    var terms = 0;
    ZadScreens.showTermsScreen = (_) async => terms++;
    await pumpOpener(tester, showPrivacyShield);
    await tester.tap(find.text(l.discPrivacyFull));
    await tester.pumpAndSettle();
    expect(terms, 1);
  });

  testWidgets('the chat card «جرّب» only closes the tour', (tester) async {
    await pumpOpener(tester, showQuickTour);
    expect(find.text(l.discTourTitle), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.widgetWithText(Card, l.discTourChat),
        matching: find.text(l.discTry),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(l.discTourTitle), findsNothing);
  });

  testWidgets('the home card «جرّب» in the tour opens the inventory world', (
    tester,
  ) async {
    final opened = <ZadWorld>[];
    ZadScreens.worldScreen = (w) =>
        (_) async => opened.add(w);
    await pumpOpener(tester, showQuickTour);
    await tester.tap(
      find.descendant(
        of: find.widgetWithText(Card, l.discTourHome),
        matching: find.text(l.discTry),
      ),
    );
    await tester.pumpAndSettle();
    expect(opened, [ZadWorld.inv]);
    expect(find.text(l.discTourTitle), findsNothing);
  });
}
