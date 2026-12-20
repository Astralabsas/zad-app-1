/// «فلوسي»: the shell's money tab is the plain `MoneyPage`. Pushed from
/// anywhere else it is the budget («الميزانية») or, on `initialTab` 1 and 2,
/// the obligations («التزاماتي») and the debts inside them.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/features/budget/presentation/budget_world.dart';
import 'package:zad/features/budget/presentation/money_page.dart';
import 'package:zad/shared/navigation/zad_slots.dart';

/// Opens the screen on [initialTab] — 0 الحركات والميزانية, 1 الاشتراكات
/// والأقساط, 2 الديون.
Future<void> showFinancesScreen(BuildContext context, {int initialTab = 0}) =>
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => FinancesScreen(initialTab: initialTab),
      ),
    );

/// The screen.
class FinancesScreen extends StatelessWidget {
  /// Creates the screen; [embedded] is فلوسي, the shell's tab, which has the
  /// shell's header and no back arrow.
  const new({this.initialTab = 0, this.embedded = false, super.key});

  /// 0 الميزانية, 1 التزاماتي, 2 التزاماتي › قروض (was الديون).
  final int initialTab;

  /// Whether the shell hosts it.
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    if (embedded) {
      return DecoratedBox(
        decoration: BoxDecoration(gradient: ZadColors.canvas),
        child: const Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(bottom: false, child: MoneyPage()),
        ),
      );
    }
    return initialTab == 0
        ? const BudgetWorld()
        : ZadSlots.subscriptionsScreen(initialTab: initialTab == 2 ? 4 : 0);
  }
}
