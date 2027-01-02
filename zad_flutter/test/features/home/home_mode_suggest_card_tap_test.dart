// The one-time «البسيط» offer: «جربه» switches home to the simple mode and
// retires the offer; «لا» only retires it. Pumped with the app theme on a
// 360 wide phone: the theme's full-width button minimum once broke this Row.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/home/presentation/home_mode_suggest_card.dart';
import 'package:zad/shared/home_mode/home_mode.dart';

import '../../support/fonts.dart';

Future<ProviderContainer> _pump(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(360, 800));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [homeModeSuggestProvider.overrideWithValue(true)],
      child: MaterialApp(
        theme: ZadTheme.light(),
        locale: const Locale('ar'),
        localizationsDelegates: ZadL10n.localizationsDelegates,
        supportedLocales: ZadL10n.supportedLocales,
        home: const Scaffold(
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
  setUpAll(loadZadFonts);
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
