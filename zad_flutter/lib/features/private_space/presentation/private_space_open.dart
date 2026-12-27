/// The open space: notes, own things, own spending and the cycle log.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat, NumberFormat;
import 'package:timezone/timezone.dart' as tz;
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/private_space/application/private_space_controller.dart';
import 'package:zad/features/private_space/domain/cycle_estimate.dart';
import 'package:zad/features/private_space/domain/private_entry.dart';
import 'package:zad/features/private_space/presentation/private_entry_dialog.dart';
import 'package:zad/features/private_space/presentation/private_space_screen.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';

/// A yes/no question; true only on the yes button.
Future<bool> _ask(BuildContext context, String question, String yes) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(question),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: Text(context.l10n.psCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(c).pop(true),
            child: Text(yes),
          ),
        ],
      ),
    ) ??
    false;

/// Asks, then deletes every row and this phone's key.
Future<void> confirmWipeSpace(BuildContext context, WidgetRef ref) async {
  final l = context.l10n;
  final controller = ref.read(privateSpaceControllerProvider.notifier);
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (!await _ask(context, l.psDeleteSpaceConfirm, l.psDelete)) return;
  if (!await controller.wipe()) {
    messenger?.showSnackBar(SnackBar(content: Text(l.psFailed)));
  }
}

/// Today on the account's calendar, at UTC midnight like the entries' days.
DateTime _today(WidgetRef ref) {
  final now = tz.TZDateTime.from(
    ref.read(nowProvider)(),
    tz.getLocation(ref.read(accountTimeZoneProvider)),
  );
  return DateTime.utc(now.year, now.month, now.day);
}

String _date(BuildContext context, DateTime day) =>
    DateFormat.yMMMd(context.dateLocale).format(day);

String _money(BuildContext context, double amount) =>
    NumberFormat.decimalPattern(context.dateLocale).format(amount);

const List<PrivateKind> _tabs = <PrivateKind>[
  PrivateKind.note,
  PrivateKind.item,
  PrivateKind.expense,
  PrivateKind.cycle,
];

/// The open space.
class PrivateSpaceOpen extends ConsumerWidget {
  /// Creates it.
  const new({super.key});

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    PrivateKind kind, [
    PrivateEntry? old,
  ]) async {
    final controller = ref.read(privateSpaceControllerProvider.notifier);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final failed = context.l10n.psFailed;
    final entry = await showPrivateEntryDialog(
      context,
      kind: kind,
      id: old?.id ?? controller.newId(),
      today: _today(ref),
      old: old,
    );
    if (entry == null) return;
    if (!await controller.save(entry)) {
      messenger?.showSnackBar(SnackBar(content: Text(failed)));
    }
  }

  Future<void> _showKey(BuildContext context, WidgetRef ref) async {
    final recovery = ref
        .read(privateSpaceControllerProvider.notifier)
        .recoveryKey;
    if (recovery == null) return;
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(context.l10n.psRecoveryTitle),
        content: SingleChildScrollView(child: RecoveryKeyBox(recovery)),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final state = ref.watch(privateSpaceControllerProvider);
    final controller = ref.read(privateSpaceControllerProvider.notifier);
    final names = <String>[
      l.psTabNotes,
      l.psTabItems,
      l.psTabExpenses,
      l.psTabCycle,
    ];
    return DefaultTabController(
      length: _tabs.length,
      child: Builder(
        builder: (context) => Scaffold(
          backgroundColor: ZadColors.canvasMid,
          appBar: AppBar(
            title: Text(l.psTitle),
            actions: <Widget>[
              IconButton(
                tooltip: l.psLock,
                onPressed: controller.lock,
                icon: const Icon(Icons.lock_outline),
              ),
              PopupMenuButton<int>(
                tooltip: l.navMore,
                onSelected: (v) => unawaited(
                  v == 0
                      ? _showKey(context, ref)
                      : confirmWipeSpace(context, ref),
                ),
                itemBuilder: (_) => <PopupMenuEntry<int>>[
                  PopupMenuItem<int>(value: 0, child: Text(l.psShowKey)),
                  PopupMenuItem<int>(value: 1, child: Text(l.psDeleteSpace)),
                ],
              ),
            ],
            bottom: TabBar(tabs: <Widget>[for (final n in names) Tab(text: n)]),
          ),
          floatingActionButton: FloatingActionButton(
            tooltip: l.psAdd,
            onPressed: () => unawaited(
              _edit(
                context,
                ref,
                _tabs[DefaultTabController.of(context).index],
              ),
            ),
            child: const Icon(Icons.add),
          ),
          body: SafeArea(
            child: TabBarView(
              children: <Widget>[
                for (final kind in _tabs) _list(context, ref, state, kind),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _list(
    BuildContext context,
    WidgetRef ref,
    PrivateSpaceState state,
    PrivateKind kind,
  ) {
    final l = context.l10n;
    final entries = state.of(kind);
    final today = _today(ref);
    final empty = switch (kind) {
      PrivateKind.item => l.psEmptyItems,
      PrivateKind.expense => l.psEmptyExpenses,
      PrivateKind.cycle => l.psEmptyCycle,
      _ => l.psEmptyNotes,
    };
    return ListView(
      // Room under the add button.
      padding: const EdgeInsets.only(bottom: 96),
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.all(ZadSpacing.md),
          child: Text(
            l.psOnlyYou,
            style: ZadType.bodySmall,
            textAlign: TextAlign.center,
          ),
        ),
        if (kind == PrivateKind.cycle) _CycleCard(state: state, today: today),
        if (kind == PrivateKind.expense)
          ListTile(
            title: Text(
              l.psTotal(
                _money(
                  context,
                  entries
                      .where(
                        (e) =>
                            e.day?.year == today.year &&
                            e.day?.month == today.month,
                      )
                      .fold<double>(0, (sum, e) => sum + (e.amount ?? 0)),
                ),
              ),
              style: ZadType.titleMedium,
            ),
            subtitle: Text(l.psNotInBudget),
          ),
        if (entries.isEmpty)
          Padding(
            padding: const EdgeInsets.all(ZadSpacing.xl),
            child: Column(
              children: <Widget>[
                Text(empty, style: ZadType.titleMedium),
                const SizedBox(height: ZadSpacing.sm),
                Text(l.psEmptyHint, style: ZadType.bodySmall),
              ],
            ),
          ),
        for (final e in entries) _row(context, ref, e),
      ],
    );
  }

  Widget _row(BuildContext context, WidgetRef ref, PrivateEntry e) {
    final l = context.l10n;
    final day = e.day == null ? '' : _date(context, e.day!);
    final (title, subtitle) = switch (e.kind) {
      PrivateKind.cycle => (
        l.psPeriodStart(day),
        <String>[
          if (e.end == null)
            l.psPeriodEndOpen
          else
            l.psPeriodEnd(_date(context, e.end!)),
          if (e.symptoms.isNotEmpty)
            e.symptoms.map((s) => symptomName(l, s)).join(' · '),
          if (e.severe) l.psSevere,
          if (e.text.isNotEmpty) e.text,
        ].join('\n'),
      ),
      PrivateKind.expense => (
        e.text,
        '${_money(context, e.amount ?? 0)} · $day',
      ),
      _ => (e.text, day),
    };
    return ListTile(
      title: Text(title),
      subtitle: subtitle.isEmpty ? null : Text(subtitle),
      onTap: () => unawaited(_edit(context, ref, e.kind, e)),
      trailing: IconButton(
        tooltip: l.psDelete,
        icon: const Icon(Icons.delete_outline),
        onPressed: () async {
          final controller = ref.read(privateSpaceControllerProvider.notifier);
          final messenger = ScaffoldMessenger.maybeOf(context);
          if (!await _ask(context, l.psDeleteConfirm, l.psDelete)) return;
          if (!await controller.remove(e.id)) {
            messenger?.showSnackBar(SnackBar(content: Text(l.psFailed)));
          }
        },
      ),
    );
  }
}

/// The estimate with its range, what it is not, and the supplies reminder.
class _CycleCard extends ConsumerWidget {
  const new({required this.state, required this.today});

  final PrivateSpaceState state;
  final DateTime today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final periods = state.of(PrivateKind.cycle);
    final estimate = estimateCycle(<DateTime>[for (final e in periods) ?e.day]);
    // Late, or the latest period marked severe: a doctor, and nothing more.
    final seeDoctor =
        (estimate?.isLate(today) ?? false) ||
        (periods.firstOrNull?.severe ?? false);
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: ZadSpacing.gutter),
      child: Padding(
        padding: const EdgeInsets.all(ZadSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (estimate == null)
              Text(l.psEstimateNeeds)
            else ...<Widget>[
              Text(
                l.psEstimate(_date(context, estimate.expected)),
                style: ZadType.titleMedium,
              ),
              Text(
                l.psEstimateRange(
                  _date(context, estimate.from),
                  _date(context, estimate.to),
                ),
              ),
            ],
            const SizedBox(height: ZadSpacing.sm),
            Text(l.psEstimateNote, style: ZadType.bodySmall),
            if (seeDoctor)
              Text(
                l.psSeeDoctor,
                style: ZadType.titleSmall.copyWith(
                  color: ZadColors.terracottaRust,
                ),
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: state.supplyReminder,
              onChanged: (on) => unawaited(
                ref
                    .read(privateSpaceControllerProvider.notifier)
                    .setSupplyReminder(on: on),
              ),
              title: Text(l.psSupply),
              subtitle: Text(l.psSupplyHint),
            ),
          ],
        ),
      ),
    );
  }
}
