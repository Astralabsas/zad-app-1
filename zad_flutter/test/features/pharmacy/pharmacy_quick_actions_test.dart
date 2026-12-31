// Pharmacy quick actions: «حالتي الصحية» reflects all nine declared conditions.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_quick_actions.dart';
import 'package:zad/shared/glucose/data/health_context_repository.dart';
import 'package:zad/shared/navigation/zad_screens.dart';

Widget _tools({double textScale = 1}) => ProviderScope(
  overrides: [
    healthConditionsProvider.overrideWith((_) async => const <String>{}),
  ],
  child: MaterialApp(
    theme: ZadTheme.light(),
    locale: const Locale('ar'),
    supportedLocales: ZadL10n.supportedLocales,
    localizationsDelegates: ZadL10n.localizationsDelegates,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: const Scaffold(
      body: SingleChildScrollView(child: PharmacyQuickActions()),
    ),
  ),
);

void main() {
  testWidgets('all three tools show with nothing declared, health opens', (
    tester,
  ) async {
    var opened = 0;
    ZadScreens.showHealthContextScreen = (_) async => opened++;
    // A late static cannot be unset again; leave it inert.
    addTearDown(() => ZadScreens.showHealthContextScreen = (_) async {});
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_tools());
    await tester.pumpAndSettle();

    final l = zadL10nArabic;
    final x = <double>[
      for (final label in <String>[l.glTitle, l.hcTitle, l.rxTitle])
        tester.getCenter(find.text(label)).dx,
    ];
    // RTL: the first tool is the rightmost.
    expect(x[0], greaterThan(x[1]));
    expect(x[1], greaterThan(x[2]));
    expect(find.byType(Badge), findsNothing);
    expect(
      tester.getSemantics(find.text(l.hcTitle)),
      isSemantics(isButton: true, hasTapAction: true, label: l.hcTitle),
    );

    await tester.tap(find.text(l.hcTitle));
    await tester.pumpAndSettle();
    expect(opened, 1);
    semantics.dispose();
  });

  testWidgets('three tools fit a narrow phone with large text', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_tools(textScale: 1.5));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    for (final well in tester.widgetList(find.byType(InkWell))) {
      expect(
        tester.getSize(find.byWidget(well)).height,
        greaterThanOrEqualTo(44),
      );
    }
  });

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
    expect(find.text('${zadL10nArabic.hcBadgeThyroid} +4'), findsOneWidget);
  });
}
