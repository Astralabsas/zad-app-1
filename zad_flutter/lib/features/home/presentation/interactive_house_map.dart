/// «البيت الحي»: the house as rooms you can enter. Each room shows one short
/// live status line and opens its real section. Draws from providers
/// defensively so a missing/slow source never blanks the screen.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/zad_look.dart';
import 'package:zad/core/design/zad_look_setting.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/home/presentation/home_needs.dart';
import 'package:zad/features/home/presentation/zad_budget_card.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/navigation/destinations.dart';
import 'package:zad/shared/navigation/shell_navigation.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/pharmacy/application/pharmacy_controller.dart';
import 'package:zad/shared/subscriptions/application/subscriptions_controller.dart';

/// The live house map card + budget card.
class InteractiveHouseMap extends ConsumerWidget {
  /// Creates the map.
  const new({super.key, this.onAsk, this.showBudget = true});

  /// "محتاج حاجة؟" action.
  final VoidCallback? onAsk;

  /// False where the page already has its own money card (Today).
  final bool showBudget;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = zadLookTokens(ref.watch(zadLookProvider));
    final rooms = _rooms(context, ref);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          key: const ValueKey<String>('live-house-map'),
          decoration: BoxDecoration(
            color: tokens.card,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: tokens.line),
          ),
          padding: const EdgeInsets.all(ZadSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      context.l10n.zadLookLiving,
                      style: ZadType.headlineMedium.copyWith(color: tokens.ink),
                    ),
                  ),
                  _AskButton(
                    label: context.l10n.houseMapNeedSomething,
                    onTap: onAsk,
                    tokens: tokens,
                  ),
                ],
              ),
              const SizedBox(height: ZadSpacing.sm),
              LayoutBuilder(
                builder: (context, c) {
                  final wide = c.maxWidth >= 360;
                  final tileW = wide ? (c.maxWidth - 8) / 2 : c.maxWidth;
                  return Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (final room in rooms)
                        SizedBox(
                          width: tileW,
                          child: _RoomTile(room: room, tokens: tokens),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        if (showBudget) ...const <Widget>[
          SizedBox(height: ZadSpacing.md),
          _LiveBudgetCard(),
        ],
      ],
    );
  }

  List<_RoomData> _rooms(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final now = ref.read(nowProvider)();
    final ok = l.houseMapAllGood;
    const loading = '...';

    String pantryStatus() {
      try {
        final shortages = ref.watch(pantryControllerProvider).shortages.length;
        if (shortages > 0) {
          return l.houseMapMissing(shortages);
        }
        return ok;
      } on Object {
        return loading;
      }
    }

    String shoppingStatus() {
      try {
        final n = ref.watch(homeNeedsProvider).length;
        if (n > 0) return l.houseMapItems(n);
        return ok;
      } on Object {
        return loading;
      }
    }

    String healthStatus() {
      try {
        final p = ref.watch(pharmacyControllerProvider);
        final due = p.today.where((s) {
          final state = s.stateAt(now);
          return state.name == 'due' || state.name == 'overdue';
        }).length;
        if (due > 0) return l.houseMapDoses(due);
        final meds = p.medicines.length;
        return meds > 0 ? l.houseMapNoDoseNow : ok;
      } on Object {
        return loading;
      }
    }

    String officeStatus() {
      try {
        final budget = ref.watch(budgetControllerProvider);
        final spendable = budget.spendable;
        if (spendable == null) return l.houseMapSetBudget;
        final fmt = NumberFormat.compact(locale: context.dateLocale);
        final cur = budget.snapshot?.currency ?? '';
        return '${fmt.format(spendable)} $cur'.trim();
      } on Object {
        return loading;
      }
    }

    String salonStatus() {
      try {
        final subs = ref.watch(subscriptionsControllerProvider);
        final due = subs.active.where((s) {
          final next = s.nextRenewalFrom(subs.today);
          if (next == null) return false;
          return !next.isAfter(subs.today.add(const Duration(days: 7)));
        }).length;
        if (due > 0) return l.houseMapRenewals(due);
        return ok;
      } on Object {
        return loading;
      }
    }

    String garageStatus() {
      // Devices provider is not wired in this build; keep the room navigable.
      return l.houseMapOpenGarage;
    }

    String gardenStatus() {
      try {
        // Family/life area: show simple ok; avoids depending on unstable providers.
        return ok;
      } on Object {
        return loading;
      }
    }

    void openMoney() =>
        ref.read(shellNavigationProvider.notifier).open(ShellTab.money);

    return <_RoomData>[
      _RoomData(
        id: 'office',
        name: l.houseMapOffice,
        status: officeStatus(),
        icon: Icons.work_outline_rounded,
        color: const Color(0xFF2E6B4F),
        onTap: openMoney,
      ),
      _RoomData(
        id: 'salon',
        name: l.houseMapLivingRoom,
        status: salonStatus(),
        icon: Icons.weekend_outlined,
        color: const Color(0xFF8A5A2B),
        onTap: () => ZadScreens.showSubscriptionsScreen(context),
      ),
      _RoomData(
        id: 'health',
        name: l.houseMapHealth,
        status: healthStatus(),
        icon: Icons.favorite_border_rounded,
        color: const Color(0xFFB24A3C),
        onTap: () =>
            ZadScreens.showHouseholdSection(context, HouseholdSection.pharmacy),
      ),
      _RoomData(
        id: 'kitchen',
        name: l.houseMapKitchen,
        status: pantryStatus(),
        icon: Icons.kitchen_outlined,
        color: const Color(0xFF4C7A3F),
        onTap: () =>
            ZadScreens.showHouseholdSection(context, HouseholdSection.pantry),
      ),
      _RoomData(
        id: 'shopping',
        name: l.houseMapShopping,
        status: shoppingStatus(),
        icon: Icons.shopping_cart_outlined,
        color: const Color(0xFF3D6F8F),
        onTap: () =>
            ZadScreens.showHouseholdSection(context, HouseholdSection.shopping),
      ),
      _RoomData(
        id: 'garage',
        name: l.houseMapGarage,
        status: garageStatus(),
        icon: Icons.garage_outlined,
        color: const Color(0xFF6B6B6B),
        onTap: () =>
            ZadScreens.showHouseholdSection(context, HouseholdSection.devices),
      ),
      _RoomData(
        id: 'garden',
        name: l.houseMapGarden,
        status: gardenStatus(),
        icon: Icons.yard_outlined,
        color: const Color(0xFF5A8A3A),
        onTap: () =>
            ref.read(shellNavigationProvider.notifier).open(ShellTab.family),
      ),
    ];
  }
}

class _RoomData {
  const new({
    required this.id,
    required this.name,
    required this.status,
    required this.icon,
    required this.color,
    required this.onTap,
  });
  final String id;
  final String name;
  final String status;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
}

class _RoomTile extends StatelessWidget {
  const new({required this.room, required this.tokens});
  final _RoomData room;
  final ZadLookTokens tokens;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: tokens.soft,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        key: ValueKey<String>('house-room-${room.id}'),
        borderRadius: BorderRadius.circular(18),
        onTap: room.onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: room.color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(room.icon, color: room.color, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      room.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ZadType.labelLarge.copyWith(
                        color: tokens.ink,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      room.status,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ZadType.labelSmall.copyWith(color: tokens.dim),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AskButton extends StatelessWidget {
  const new({
    required this.label,
    required this.onTap,
    required this.tokens,
  });
  final String label;
  final VoidCallback? onTap;
  final ZadLookTokens tokens;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      key: const ValueKey<String>('house-ask'),
      onPressed: onTap,
      icon: const Icon(Icons.auto_awesome_rounded, size: 18),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      style: TextButton.styleFrom(
        foregroundColor: tokens.onAccent,
        backgroundColor: tokens.accent,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        shape: const StadiumBorder(),
      ),
    );
  }
}

class _LiveBudgetCard extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final tokens = zadLookTokens(ref.watch(zadLookProvider));
    final money = ref.watch(budgetControllerProvider);
    final snap = money.snapshot;
    final spendable = money.spendable;
    final currency = snap?.currency ?? '';
    final fmt = NumberFormat('#,##0', 'en');
    String n(num? v) => v == null ? '—' : fmt.format(v);
    final left = snap?.daysLeft ?? 0;
    final cycle = snap?.cycleLengthDays ?? 0;
    final room = money.spent + (spendable ?? 0);

    return ZadBudgetCard(
      tokens: tokens,
      title: l.homeFigureMoney,
      amount: n(spendable),
      currency: currency,
      spentShare: room > 0 ? money.spent / room : 0,
      todayShare: cycle > 0 ? (cycle - left) / cycle : 0,
      todayLabel: l.budgetCardToday,
      figures: <(String, String)>[
        (l.budgetCardSpent, n(money.spent)),
        (l.budgetCardReserved, n(snap?.committed)),
        (l.budgetCardDaysLeft, '$left'),
      ],
      primaryLabel: l.budgetCardLog,
      onPrimary: () => ZadScreens.showQuickExpenseSheet(context),
      secondaryLabel: l.budgetCardDetails,
      onSecondary: () => spendable == null
          ? ZadScreens.showMonthlyLimitSheet(context)
          : ref.read(shellNavigationProvider.notifier).open(ShellTab.money),
      onTap: () => spendable == null
          ? ZadScreens.showMonthlyLimitSheet(context)
          : ref.read(shellNavigationProvider.notifier).open(ShellTab.money),
    );
  }
}
