// The one-time «البسيط» offer: «جربه» switches home to the simple mode and
// retires the offer; «لا» only retires it.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/home/presentation/home_mode_suggest_card.dart';
import 'package:zad/shared/home_mode/home_mode.dart';

Future<ProviderContainer> _pump(WidgetTester tester) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [homeModeSuggestProvider.overrideWithValue(true)],
      child: const MaterialApp(
        locale: Locale('ar'),
        localizationsDelegates: ZadL10n.localizationsDelegates,
        supportedLocales: ZadL10n.supportedLocales,
        home: Scaffold(
          body: HomeModeSuggestCard(),
        ),
      ),
    ),
  );
  return ProviderScope.containerOf(
    tester.element(find.byType(HomeModeSuggestCard)),
  );
}

void main() {
  final l = lookupZadL10n(const Locale('ar'));

  testWidgets('«جربه» switches to the simple mode and retires the offer', (
    tester,
  ) async {
    final container = await _pump(tester);
    expect(container.read(homeModeProvider), HomeMode.current);
    await tester.tap(find.byKey(const ValueKey<String>('home-mode-try')));
    await tester.pump();
    expect(container.read(homeModeProvider), HomeMode.simple);
    expect(container.read(homeModeSuggestedProvider), isTrue);
  });

  testWidgets('«لا» keeps the current mode and retires the offer', (
    tester,
  ) async {
    final container = await _pump(tester);
    await tester.tap(find.text(l.homeModeSuggestNo));
    await tester.pump();
    expect(container.read(homeModeProvider), HomeMode.current);
    expect(container.read(homeModeSuggestedProvider), isTrue);
  });
}
