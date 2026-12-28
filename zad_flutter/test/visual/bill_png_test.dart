// A camera, not a gate: the real bills tab with a January electricity bill, for the promo special.
@Tags(['screens-png'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/obligations/application/obligations_controller.dart';
import 'package:zad/features/obligations/domain/obligation.dart';
import 'package:zad/features/subscriptions/presentation/subscriptions_screen.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/market/application/shown_currency.dart';
import 'package:zad/shared/subscriptions/application/subscriptions_controller.dart';
import 'package:zad/shared/subscriptions/domain/subscription.dart';

import '../support/fonts.dart';
import '../support/quiet_household.dart';

final DateTime _today = DateTime.utc(2026, 12, 31);

class _Subs extends SubscriptionsController {
  @override
  SubscriptionsView build() =>
      SubscriptionsView(items: const <Subscription>[], today: _today);

  @override
  Future<void> refresh({bool force = false}) async {}
}

class _Obligations extends ObligationsController {
  @override
  ObligationsView build() => ObligationsView(
    items: const <Obligation>[
      Obligation(
        id: 'e',
        userId: 'u',
        title: 'فاتورة الكهرباء',
        amount: 322,
        dueDay: 5,
        kind: ObligationKind.utility,
      ),
      Obligation(
        id: 'n',
        userId: 'u',
        title: 'الإنترنت',
        amount: 250,
        dueDay: 10,
        kind: ObligationKind.utility,
      ),
    ],
    today: _today,
  );

  @override
  Future<void> refresh({bool force = false}) async {}
}

class _Budget extends BudgetController {
  @override
  BudgetView build() => const BudgetView();
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting();
    await loadZadFonts();
  });

  testWidgets('bills', (tester) async {
    tester.view
      ..physicalSize = const Size(1080, 3600)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    debugDisableShadows = false;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...quietOrbOverrides,
          adsAllowedProvider.overrideWithValue(false),
          shownCurrencyProvider.overrideWithValue('ر.س'),
          subscriptionsControllerProvider.overrideWith(_Subs.new),
          obligationsControllerProvider.overrideWith(_Obligations.new),
          budgetControllerProvider.overrideWith(_Budget.new),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ZadTheme.light(),
          locale: const Locale('ar', 'SA'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: const [
            ZadL10n.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: const SubscriptionsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('فواتير'));
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    expect(find.text('فاتورة الكهرباء'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('out/bills.png'),
    );
    debugDisableShadows = true;
  });
}
