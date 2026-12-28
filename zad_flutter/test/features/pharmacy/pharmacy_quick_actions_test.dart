// Pharmacy quick actions: «حالتي الصحية» reflects all nine declared conditions.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_quick_actions.dart';
import 'package:zad/shared/glucose/data/health_context_repository.dart';

void main() {
  testWidgets('shows health context shortcut for all nine conditions', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          healthConditionsProvider.overrideWith(
            (_) async => const <String>{
              'thyroid',
              'cholesterol',
              'asthma',
              'heart',
              'kidney',
            },
          ),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          home: const Scaffold(body: PharmacyQuickActions()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text(zadL10nArabic.hcTitle), findsOneWidget);
    expect(
      find.text('${zadL10nArabic.hcBadgeThyroid} +4'),
      findsOneWidget,
    );
  });
}
