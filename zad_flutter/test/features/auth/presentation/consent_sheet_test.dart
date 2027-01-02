import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/auth/presentation/consent_sheet.dart';
import 'package:zad/features/auth/presentation/terms_content.dart';

import '../../../support/quiet_household.dart';

void main() {
  late ZadL10n l;
  setUpAll(() async => l = await ZadL10n.delegate.load(const Locale('ar')));

  // Opens the sheet; records the sheet's answer and every URL it asked to open.
  Future<({List<bool?> answers, List<Uri> urls})> openSheet(
    WidgetTester tester, {
    bool opens = true,
  }) async {
    final answers = <bool?>[];
    final urls = <Uri>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: quietOrbOverrides,
        child: MaterialApp(
          locale: const Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () async => answers.add(
                    await showConsentSheet(
                      context,
                      openUrl: (u) async {
                        urls.add(u);
                        return opens;
                      },
                    ),
                  ),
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
    expect(find.text(l.consentTitle), findsOneWidget);
    return (answers: answers, urls: urls);
  }

  testWidgets('the privacy link asks to open the privacy policy', (
    tester,
  ) async {
    final r = await openSheet(tester);
    await tester.tap(find.text(l.consentPrivacyLink));
    await tester.pumpAndSettle();
    expect(r.urls, <Uri>[Uri.parse(kPrivacyPolicyUrl)]);
    expect(find.text(l.consentTitle), findsOneWidget);
  });

  testWidgets('the terms link asks to open the terms', (tester) async {
    final r = await openSheet(tester);
    await tester.tap(find.text(l.consentTermsLink));
    await tester.pumpAndSettle();
    expect(r.urls, <Uri>[Uri.parse(kTermsUrl)]);
    expect(find.text(l.consentTitle), findsOneWidget);
  });

  testWidgets('a link that will not open shows its address instead', (
    tester,
  ) async {
    await openSheet(tester, opens: false);
    await tester.tap(find.text(l.consentPrivacyLink));
    await tester.pumpAndSettle();
    expect(find.text(kPrivacyPolicyUrl), findsOneWidget);
  });

  testWidgets('the decline button closes the sheet with false', (tester) async {
    final r = await openSheet(tester);
    await tester.tap(find.text(l.authTermsDecline));
    await tester.pumpAndSettle();
    expect(find.text(l.consentTitle), findsNothing);
    expect(r.answers, <bool?>[false]);
  });

  testWidgets('the accept button closes the sheet with true', (tester) async {
    final r = await openSheet(tester);
    await tester.tap(find.text(l.authTermsAccept));
    await tester.pumpAndSettle();
    expect(find.text(l.consentTitle), findsNothing);
    expect(r.answers, <bool?>[true]);
  });
}
