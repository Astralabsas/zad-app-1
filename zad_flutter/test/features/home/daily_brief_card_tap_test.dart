// The daily brief card's two buttons open the matching shell tab.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/brain/presentation/daily_brief_card.dart';
import 'package:zad/shared/brain/domain/daily_brief.dart';
import 'package:zad/shared/brain/presentation/daily_brief_lines.dart';
import 'package:zad/shared/navigation/shell_navigation.dart';

void main() {
  final l10n = lookupZadL10n(const Locale('ar'));

  testWidgets('the brain link opens the assistant tab, ask Zad opens chat', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dailyBriefProvider.overrideWithValue(const <BriefItem>[]),
        ],
        child: const MaterialApp(
          locale: Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(child: DailyBriefCard()),
          ),
        ),
      ),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(DailyBriefCard)),
    );

    await tester.tap(find.text(l10n.drawerBrain));
    await tester.pump();
    expect(container.read(shellNavigationProvider), ShellTab.assistant);

    container.read(shellNavigationProvider.notifier).open(ShellTab.home);
    await tester.pump();
    await tester.tap(find.text(l10n.briefAskZad));
    await tester.pump();
    expect(container.read(shellNavigationProvider), ShellTab.chat);
  });
}
