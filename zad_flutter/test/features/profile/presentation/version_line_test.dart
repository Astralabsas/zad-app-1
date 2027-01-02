import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/profile/presentation/version_line.dart';
import 'package:zad/shared/support/support_tools.dart';

void main() {
  late ZadL10n l;
  setUpAll(() async => l = await ZadL10n.delegate.load(const Locale('ar')));

  Future<ProviderContainer> pump(WidgetTester tester) async {
    final container = ProviderContainer(
      overrides: [appVersionProvider.overrideWith((ref) async => '1.4.5')],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          locale: Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: Scaffold(body: Center(child: VersionLine())),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('six taps in a row do not open the support tools', (
    tester,
  ) async {
    final container = await pump(tester);
    final line = find.text(l.settingsVersion('1.4.5'));
    expect(line, findsOneWidget);

    for (var i = 0; i < kSupportTaps - 1; i++) {
      await tester.tap(line);
      await tester.pump();
    }
    await tester.pump(const Duration(seconds: 3));

    expect(container.read(supportUnlockProvider), isFalse);
    expect(find.text(l.settingsSupportOpen), findsNothing);
  });

  testWidgets('the seventh tap opens the support tools and says so', (
    tester,
  ) async {
    final container = await pump(tester);
    final line = find.text(l.settingsVersion('1.4.5'));

    for (var i = 0; i < kSupportTaps; i++) {
      await tester.tap(line);
      await tester.pump();
    }
    await tester.pumpAndSettle();

    expect(container.read(supportUnlockProvider), isTrue);
    expect(find.text(l.settingsSupportOpen), findsOneWidget);
  });
}
