/// One status card per world, each reading its own `zad_view_*` answer.
///
/// A card renders nothing while the answer loads, when it fails, when the
/// server says `ok: false` (a minor in the pharmacy), or when it has nothing
/// to say — a world never waits on or breaks because of its card.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/generated/zad_views.g.dart'
    show ViewAction, ZadMoneyView, ZadViewAction;
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/budget/domain/budget_snapshot.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/pharmacy/application/pharmacy_controller.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/domain/family_roster.dart';
import 'package:zad/shared/worlds/domain/world_view.dart';
import 'package:zad/shared/worlds/presentation/world_status_card.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// What an action id opens, through the app's own screens. Null for an id
/// this build has no screen for — such an action is dropped, not shown dead.
VoidCallback? _opener(BuildContext c, ZadViewAction? id) => switch (id) {
  ZadViewAction.addExpense => () => unawaited(
    ZadScreens.showQuickExpenseSheet(c),
  ),
  ZadViewAction.addIncome => () => unawaited(
    ZadScreens.showAddTransactionSheet(c),
  ),
  ZadViewAction.addPantryItem ||
  ZadViewAction.addItem ||
  ZadViewAction.restock => () => unawaited(ZadScreens.showAddPantrySheet(c)),
  ZadViewAction.addPharmacyItem => () => unawaited(
    ZadScreens.showAddMedicineSheet(c),
  ),
  _ => null,
};

/// The server's `available_actions` as buttons, unknown ids dropped.
List<WorldStatusAction> worldActions(
  BuildContext context,
  List<ViewAction> actions,
) => <WorldStatusAction>[
  for (final a in actions)
    if (a.label.isNotEmpty)
      if (_opener(context, a.id) case final open?)
        WorldStatusAction(label: a.label, onTap: open),
];

String _int(double v) => NumberFormat('#,##0', 'en').format(v);

WorldStatusTone _tone(WorldLevel l) => switch (l) {
  WorldLevel.out => WorldStatusTone.alert,
  WorldLevel.low => WorldStatusTone.warn,
  WorldLevel.ok => WorldStatusTone.calm,
};

List<WorldStatusRow> _itemRows(
  ZadL10n l,
  List<WorldViewRow> promise,
  List<WorldViewRow> items,
) {
  final src = promise.isNotEmpty
      ? promise
      : <WorldViewRow>[
          for (final i in items)
            if (i.level != WorldLevel.ok) i,
        ];
  return <WorldStatusRow>[
    for (final i in src.take(WorldStatusCard.maxRows))
      WorldStatusRow(
        title: i.name,
        trailing: i.level == WorldLevel.out
            ? l.wsOutOfStock
            : i.daysLeft == null
            ? null
            : l.wsDaysLeft(i.daysLeft!.floor()),
        tone: promise.isNotEmpty && i.level == WorldLevel.ok
            ? WorldStatusTone.warn
            : _tone(i.level),
      ),
  ];
}

/// المخزون.
class PantryStatusCard extends ConsumerWidget {
  /// Creates the card.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = ref.watch(pantryViewProvider).value;
    final low = v?.n('low_stock');
    if (v == null || low == null) return const SizedBox.shrink();
    final l = context.l10n;
    final runs = v.n('runs_out_48h');
    final exp = v.n('expiring_7d');
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: WorldStatusCard(
        accent: ZadWorldColors.inventory,
        // The pantry controller's count, so this agrees with the headline
        // and Home's badge (the server's `low_stock` is only the gate).
        headline: _int(
          ref
              .watch(
                pantryControllerProvider.select((p) => p.runningLow.length),
              )
              .toDouble(),
        ),
        label: l.wsLowStock,
        subtitle: runs != null && runs > 0
            ? l.wsRunsOut48h(runs.toInt())
            : exp != null && exp > 0
            ? l.wsExpiring7d(exp.toInt())
            : null,
        // What ran out is on the shopping list, not listed again here.
        rows: _itemRows(l, v.promise48h, <WorldViewRow>[
          for (final i in v.items)
            if (i.level != WorldLevel.out) i,
        ]),
        actions: worldActions(context, v.actions),
      ),
    );
  }
}

/// الصيدلية. Renders nothing for a minor (`ok: false`).
class PharmacyStatusCard extends ConsumerWidget {
  /// Creates the card.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = ref.watch(pharmacyViewProvider).value;
    final active = v?.n('medicines_active');
    if (v == null || active == null) return const SizedBox.shrink();
    final l = context.l10n;
    final missed = v.n('missed_doses_7d');
    final hasLocal = ref.watch(
      pharmacyControllerProvider.select((p) => p.medicines.isNotEmpty),
    );
    final activeCount = ref.watch(
      pharmacyControllerProvider.select(
        (p) => p.medicines.where((m) => !m.isFinishedCourse).length,
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: WorldStatusCard(
        accent: ZadWorldColors.pharmacy,
        headline: _int(hasLocal ? activeCount.toDouble() : active),
        label: l.wsMedicines,
        subtitle: missed != null && missed > 0
            ? l.wsMissed7d(missed.toInt())
            : null,
        rows: <WorldStatusRow>[
          if (v.nextDose case final n?)
            WorldStatusRow(title: l.wsNextDose(n.name)),
          ..._itemRows(l, const <WorldViewRow>[], v.items),
        ].take(WorldStatusCard.maxRows).toList(),
        actions: worldActions(context, v.actions),
      ),
    );
  }
}

/// الميزانية, from `zad_view_money`.
class MoneyStatusCard extends ConsumerWidget {
  /// Creates the card.
  const new({required this.currency, super.key});

  /// The currency suffix.
  final String currency;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = ref.watch(moneyViewProvider).value;
    final available = v?.available?.value;
    if (v == null || available == null) return const SizedBox.shrink();
    final l = context.l10n;
    String money(double x) => '${_int(x)} $currency'.trim();
    final perDay = v.dailyAllowanceLeft?.value;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: WorldStatusCard(
        accent: ZadWorldColors.budget,
        headline: money(available),
        label: l.wsAvailable,
        subtitle: perDay != null && perDay > 0
            ? l.wsPerDay(money(perDay))
            : null,
        rows: _moneyRows(l, v, money),
        actions: worldActions(context, v.availableActions),
      ),
    );
  }
}

List<WorldStatusRow> _moneyRows(
  ZadL10n l,
  ZadMoneyView v,
  String Function(double) money,
) => <WorldStatusRow>[
  // The server's own word («OVER») is a code, and a calm month needs no line.
  ...switch (BudgetThreat.fromWire(v.threat?.value)) {
    BudgetThreat.over => <WorldStatusRow>[
      WorldStatusRow(title: l.budgetOver, tone: WorldStatusTone.alert),
    ],
    BudgetThreat.danger || BudgetThreat.watch => <WorldStatusRow>[
      WorldStatusRow(title: l.balAhead, tone: WorldStatusTone.warn),
    ],
    BudgetThreat.safe || BudgetThreat.unknown => const <WorldStatusRow>[],
  },
  if (v.debtsCount?.value case final c? when c > 0)
    WorldStatusRow(
      title: l.wsDebtsRow(c.toInt()),
      trailing: v.debtsRemaining?.value == null
          ? null
          : money(v.debtsRemaining!.value!),
      tone: WorldStatusTone.warn,
    ),
  if (v.subscriptionsCount?.value case final c? when c > 0)
    WorldStatusRow(
      title: l.wsSubsRow(c.toInt()),
      trailing: v.subscriptionsAmount?.value == null
          ? null
          : money(v.subscriptionsAmount!.value!),
    ),
].take(WorldStatusCard.maxRows).toList();

/// العيلة: who needs a look, from the roster.
class FamilyStatusCard extends ConsumerWidget {
  /// Creates the card.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roster = ref.watch(familyRosterProvider).value;
    if (roster == null) return const SizedBox.shrink();
    final l = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: WorldStatusCard(
        accent: ZadWorldColors.family,
        headline: _int(roster.members.length.toDouble()),
        label: l.wsFamilyMembers,
        rows: <WorldStatusRow>[
          for (final RosterMember m in roster.members)
            if ((m.missedDoses ?? 0) > 0)
              WorldStatusRow(
                title: m.name,
                trailing: l.wsMemberMissed(m.missedDoses!),
                tone: WorldStatusTone.warn,
              ),
        ],
        // A missed dose is not only read: one tap to the pharmacy.
        actions: <WorldStatusAction>[
          if (roster.members.any((m) => (m.missedDoses ?? 0) > 0))
            if (ZadScreens.worldScreen(ZadWorld.ph) case final open?)
              WorldStatusAction(
                label: l.wsMissedAction,
                onTap: () => unawaited(open(context)),
              ),
        ],
      ),
    );
  }
}
