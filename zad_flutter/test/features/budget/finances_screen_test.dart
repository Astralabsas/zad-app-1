// «فلوسي»: the shell's money tab is a plain title, one card, two actions, the
// latest movements and one «المزيد» list; pushed, it is the budget or the
// obligations. All from the controllers the rest of the app already uses.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/budget/presentation/budget_world.dart';
import 'package:zad/features/budget/presentation/finances_screen.dart';
import 'package:zad/features/budget/presentation/money_page.dart';
import 'package:zad/features/obligations/application/obligations_controller.dart';
import 'package:zad/features/obligations/domain/obligation.dart';
import 'package:zad/features/subscriptions/presentation/subscriptions_screen.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/budget/application/category_budgets_controller.dart';
import 'package:zad/shared/budget/domain/budget_snapshot.dart';
import 'package:zad/shared/modes/application/modes_controller.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/settings/application/settings_controller.dart';
import 'package:zad/shared/settings/domain/account_settings.dart';
import 'package:zad/shared/subscriptions/application/subscriptions_controller.dart';
import 'package:zad/shared/subscriptions/domain/subscription.dart';
import 'package:zad/shared/transactions/application/transactions_controller.dart';
import 'package:zad/shared/transactions/domain/transaction.dart';

import '../../support/fonts.dart';
import '../../support/quiet_household.dart';

final DateTime _today = DateTime.utc(2026, 9, 25);

class _Budget extends BudgetController {
  new([this.view = const BudgetView()]);

  final BudgetView view;

  @override
  BudgetView build() => view;
}

BudgetView _realBudget() => BudgetView(
  snapshot: BudgetSnapshot(
    userId: 'u',
    currency: 'ج.م',
    timeZone: 'Africa/Cairo',
    spent: 4760,
    income: 8000,
    committed: 3000,
    daysLeft: 12,
    cycleLengthDays: 30,
    threat: BudgetThreat.safe,
    unverifiedCount: 0,
    computedAt: DateTime.utc(2026, 9, 25),
    available: 1240,
    remaining: 4240,
    openingBalance: 5000,
    limitConfirmed: true,
    cycleEnd: DateTime.utc(2026, 10, 7),
  ),
);

class _Settings extends SettingsController {
  @override
  SettingsView build() =>
      const SettingsView(settings: AccountSettings(monthlyLimit: 5000));
}

class _Txns extends TransactionsController {
  @override
  TransactionsView build() => TransactionsView(
    rows: <ZadTransaction>[
      ZadTransaction.fromJson(<String, dynamic>{
        'id': 't',
        'user_id': 'u',
        'amount': 400,
        'title': 'سوبرماركت',
        'created_at': '2026-09-20T10:00:00Z',
        'txn_kind': 'expense',
        'is_expense': true,
        'category': 'البقالة',
      }),
    ],
  );

  @override
  Future<void> refresh({bool force = false}) async {}
}

class _Obligations extends ObligationsController {
  @override
  ObligationsView build() => ObligationsView(
    today: _today,
    items: const <Obligation>[
      Obligation(
        id: 'r',
        userId: 'u',
        title: 'إيجار الشقة',
        amount: 3000,
        dueDay: 28,
      ),
    ],
  );

  @override
  Future<void> refresh({bool force = false}) async {}
}

class _Subs extends SubscriptionsController {
  @override
  SubscriptionsView build() =>
      SubscriptionsView(items: const <Subscription>[], today: _today);

  @override
  Future<void> refresh({bool force = false}) async {}
}

void main() {
  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
    await loadZadFonts();
  });

  // The budget page reads the device box. Opened here, never inside
  // testWidgets: a Hive write under the fake clock never completes.
  late Directory dir;
  late ZadLocalStore store;
  final opened = <String>[];

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zad_finances_test');
    Hive.init(dir.path);
    store = await ZadLocalStore.open();
    opened.clear();
    ZadScreens.worldScreen = (w) =>
        (c) async => opened.add(w.name);
    ZadScreens.showQuickExpenseSheet = (c) async => opened.add('expense');
    ZadScreens.openZadCamera = (c) async => opened.add('camera');
    ZadScreens.showFinancesScreen = (c, {initialTab = 0}) async =>
        opened.add('finances$initialTab');
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  Future<void> pumpFinances(
    WidgetTester tester, {
    BudgetView view = const BudgetView(),
    Size size = const Size(360, 640),
    bool embedded = true,
    int initialTab = 0,
    double textScale = 1.3,
    bool dark = false,
  }) async {
    ZadColors.isDark = dark;
    addTearDown(() => ZadColors.isDark = false);
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          budgetControllerProvider.overrideWith(() => _Budget(view)),
          settingsControllerProvider.overrideWith(_Settings.new),
          transactionsControllerProvider.overrideWith(_Txns.new),
          obligationsControllerProvider.overrideWith(_Obligations.new),
          subscriptionsControllerProvider.overrideWith(_Subs.new),
          categoryBudgetsProvider.overrideWith(_NoCeilings.new),
          ...quietOrbOverrides,
          modesControllerProvider.overrideWith(QuietModes.new),
          localStoreProvider.overrideWithValue(store),
          supabaseClientProvider.overrideWithValue(quietSupabase),
        ],
        child: MaterialApp(
          theme: dark ? ZadTheme.dark() : ZadTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: FinancesScreen(embedded: embedded, initialTab: initialTab),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('the tab: title, the one card, two actions, movements', (
    tester,
  ) async {
    await pumpFinances(tester, view: _realBudget(), textScale: 1);
    expect(find.text('الفلوس'), findsOneWidget);
    expect(find.text('متاح النهارده'), findsOneWidget);
    // 1,240 available over 12 days left is 103 a day.
    expect(find.text('103'), findsOneWidget);
    expect(find.text('4,760'), findsOneWidget, reason: 'spent');
    expect(find.text('3,000'), findsOneWidget, reason: 'reserved');
    expect(find.text('1,240'), findsOneWidget, reason: 'left');
    expect(find.byKey(const ValueKey<String>('money-expense')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('money-receipt')), findsOneWidget);
    expect(find.text('سوبرماركت'), findsOneWidget);
    expect(find.byType(MoneyPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the two actions open the existing sheet and camera', (
    tester,
  ) async {
    await pumpFinances(tester, view: _realBudget());
    await tester.tap(find.byKey(const ValueKey<String>('money-expense')));
    await tester.tap(find.byKey(const ValueKey<String>('money-receipt')));
    expect(opened, <String>['expense', 'camera']);
  });

  testWidgets('the rest is one «المزيد» list, each line opening its screen', (
    tester,
  ) async {
    await pumpFinances(tester, view: _realBudget());
    final more = find.byKey(const ValueKey<String>('more-list'));
    await tester.scrollUntilVisible(more, 200);
    for (final label in <String>[
      'فلوسي',
      'الاشتراكات',
      'الديون',
      'كشف الحساب',
      'المعاملات',
    ]) {
      final row = find.descendant(of: more, matching: find.text(label));
      expect(row, findsOneWidget, reason: label);
      await tester.ensureVisible(row);
      await tester.pump();
      await tester.tap(row);
    }
    expect(opened, <String>['budget', 'subs', 'finances2', 'stmt', 'tx']);
  });

  testWidgets('no budget yet: a plain line and a way to set one', (
    tester,
  ) async {
    await pumpFinances(tester);
    expect(find.text('لسه محددتش ميزانيتك'), findsOneWidget);
    expect(find.text('تعديل الرصيد'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no overflow at 360dp, 1.3x text, light and dark', (
    tester,
  ) async {
    for (final dark in <bool>[false, true]) {
      await pumpFinances(tester, view: _realBudget(), dark: dark);
      await tester.drag(find.byType(ListView), const Offset(0, -2000));
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('every button is at least 44dp', (tester) async {
    await pumpFinances(tester, view: _realBudget());
    for (final k in <String>['money-expense', 'money-receipt']) {
      expect(
        tester.getSize(find.byKey(ValueKey<String>(k))).height,
        greaterThanOrEqualTo(44),
      );
    }
  });

  testWidgets('pushed: the budget, or the obligations on tab 1', (
    tester,
  ) async {
    await pumpFinances(tester, embedded: false, size: const Size(400, 2400));
    expect(find.byType(BudgetWorld), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await pumpFinances(
      tester,
      embedded: false,
      initialTab: 1,
      size: const Size(400, 2400),
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(SubscriptionsScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}

class _NoCeilings extends CategoryBudgetsController {
  @override
  Map<String, double> build() => const <String, double>{};
}
