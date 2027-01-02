import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/budget/presentation/budget_suggestion.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/settings/application/settings_controller.dart';

// What the card asked for in the current test.
List<double> limits = <double>[];
int refreshes = 0;

class _Settings extends SettingsController {
  @override
  SettingsView build() => const SettingsView();

  @override
  Future<bool> setMonthlyLimit(double limit) async {
    limits.add(limit);
    return true;
  }
}

class _Budget extends BudgetController {
  @override
  BudgetView build() => const BudgetView();

  @override
  Future<void> refresh({bool force = false}) async {
    refreshes++;
  }
}

void main() {
  late Directory dir;
  late Box<String> device;

  setUpAll(() async {
    dir = await Directory.systemTemp.createTemp('zad_budget_card');
    Hive.init(dir.path);
    device = await Hive.openBox<String>('device');
  });

  tearDownAll(() => dir.delete(recursive: true).ignore());

  Future<void> pump(WidgetTester tester) async {
    limits = <double>[];
    refreshes = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          budgetSuggestionProvider.overrideWithValue(1200),
          localStoreProvider.overrideWithValue(
            ZadLocalStore(
              outbox: device,
              transactions: device,
              documents: device,
              chat: device,
              inventory: device,
              shopping: device,
              pharmacy: device,
              subscriptions: device,
              device: device,
            ),
          ),
          settingsControllerProvider.overrideWith(_Settings.new),
          budgetControllerProvider.overrideWith(_Budget.new),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: const Scaffold(body: BudgetSuggestionCard(currency: 'ج.م')),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('apply sets the monthly limit to the suggested figure', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.byType(FilledButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(limits, [1200]);
    expect(refreshes, 1);
  });

  testWidgets('dismiss remembers the figure and leaves the limit alone', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.byType(OutlinedButton));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    expect(device.get('zad_prefs:dismissed_budget_suggestion'), '1200.0');
    expect(limits, isEmpty);
    expect(refreshes, 0);
  });
}
