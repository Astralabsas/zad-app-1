import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/home/presentation/paste_message_sheet.dart';

void main() {
  late ZadL10n l;
  setUpAll(() async => l = await ZadL10n.delegate.load(const Locale('ar')));

  // Opens the sheet from a button, with nobody signed in: a send then
  // cannot queue anything, so it reports that it did not go.
  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [signedInUserIdProvider.overrideWithValue(() => null)],
        child: MaterialApp(
          locale: const Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => showPasteMessageSheet(context),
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
    expect(find.text(l.pasteMessageTitle), findsOneWidget);
  }

  testWidgets('send with a message that cannot be queued says it did not go', (
    tester,
  ) async {
    await pump(tester);
    await tester.enterText(find.byType(TextField), 'تم خصم 120 جنيه');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, l.pasteMessageSend));
    await tester.pumpAndSettle();
    expect(find.text(l.pasteMessageFailed), findsOneWidget);
    expect(find.text(l.pasteMessageTitle), findsOneWidget);
  });

  testWidgets('send with an empty box does nothing', (tester) async {
    await pump(tester);
    await tester.tap(find.widgetWithText(FilledButton, l.pasteMessageSend));
    await tester.pumpAndSettle();
    expect(find.text(l.pasteMessageFailed), findsNothing);
    expect(find.text(l.pasteMessageTitle), findsOneWidget);
  });
}
