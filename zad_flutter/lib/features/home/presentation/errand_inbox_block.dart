/// The family requests waiting on this member, as cards on Home.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:zad/core/design/zad_look.dart';
import 'package:zad/core/design/zad_look_setting.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/home/domain/approval_headroom.dart';
import 'package:zad/features/home/presentation/zad_request_card.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/errands/data/errand_inbox.dart';
import 'package:zad/shared/market/domain/market.dart';

/// One card per open request; draws nothing while loading, on error or empty.
class ErrandInboxBlock extends ConsumerWidget {
  /// Creates the block.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(errandInboxProvider).value ?? const <Errand>[];
    if (list.isEmpty) return const SizedBox.shrink();
    final tokens = zadLookTokens(ref.watch(zadLookProvider));
    return Column(
      children: <Widget>[
        for (final e in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _card(context, ref, tokens, e),
          ),
      ],
    );
  }

  Widget _card(
    BuildContext context,
    WidgetRef ref,
    ZadLookTokens tokens,
    Errand e,
  ) {
    final l = context.l10n;
    final acts = ref.read(errandActionsProvider);
    Future<void> run(Future<String?> f) async {
      final err = await f;
      if (err != null && context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(errandReasonText(l, err))));
      }
    }

    final open = e.status == 'pending' || e.status == 'delivered';
    if (e.role == 'received' && open) {
      return ZadRequestCard(
        tokens: tokens,
        from: e.fromAlias,
        message: e.text,
        status: l.errandStWaiting,
        acceptLabel: l.errandAccept,
        onAccept: () => run(acts.answer(e.id, accept: true)),
        declineLabel: l.errandDecline,
        onDecline: () => run(acts.answer(e.id, accept: false)),
      );
    }
    if (e.role == 'approve') {
      final item = '${e.item ?? e.text}${e.qty == null ? '' : ' × ${e.qty}'}';
      return ZadRequestCard(
        tokens: tokens,
        from: e.toAlias,
        message: item,
        status: [
          l.errandApproveAsk(e.toAlias, '${e.houseAmount ?? ''}'),
          ?_headroomLine(context, ref, e.houseAmount),
        ].join('\n'),
        acceptLabel: l.errandApprove,
        onAccept: () => run(acts.approve(e.id, ok: true)),
        declineLabel: l.errandReject,
        onDecline: () => run(acts.approve(e.id, ok: false)),
      );
    }
    if (e.role == 'sent' && e.status == 'alt_proposed') {
      return ZadRequestCard(
        tokens: tokens,
        from: e.toAlias,
        message: e.text,
        status: l.errandAltAsk(e.altItem ?? ''),
        acceptLabel: l.errandAltYes,
        onAccept: () => run(acts.altAnswer(e.id, ok: true)),
        declineLabel: l.errandAltNo,
        onDecline: () => run(acts.altAnswer(e.id, ok: false)),
      );
    }
    final runner = e.role == 'received';
    // An agreed day-plan part: the only requests that are done with no done_at.
    if (runner && e.status == 'done' && !e.confirmed) {
      return ZadRequestCard(
        tokens: tokens,
        from: e.fromAlias,
        message: e.text,
        status: l.errandStAgreed,
        acceptKey: const ValueKey<String>('errand-plan-done'),
        acceptLabel: l.errandPlanDone,
        onAccept: () => run(acts.planAnswer(e.id, done: true)),
        declineKey: const ValueKey<String>('errand-plan-cant'),
        declineLabel: l.errandPlanCant,
        onDecline: () => run(acts.planAnswer(e.id, done: false)),
      );
    }
    final buy =
        runner &&
        (e.status == 'accepted' ||
            e.status == 'alt_accepted' ||
            e.status == 'approval_declined');
    final status = switch (e.status) {
      'alt_proposed' => l.errandStAltProposed,
      'alt_accepted' => l.errandStAltAccepted,
      'unavailable' => l.errandStUnavailable,
      'expired' => l.errandStExpired,
      'accepted' => l.errandStAccepted,
      'awaiting_approval' => l.errandStAwaitApproval,
      'approval_declined' => l.errandStApprovalDeclined,
      'done' => e.confirmed ? l.errandStDone : l.errandStAgreed,
      'declined' => l.errandStDeclined,
      _ => l.errandStWaiting,
    };
    final unavailable = runner && e.status == 'accepted';
    return ZadRequestCard(
      tokens: tokens,
      from: e.role == 'sent' ? e.toAlias : e.fromAlias,
      message: e.text,
      status: status,
      acceptKey: const ValueKey<String>('errand-bought'),
      acceptLabel: buy ? l.errandBought : null,
      onAccept: buy ? () => _bought(context, e, acts, run) : null,
      declineKey: const ValueKey<String>('errand-unavailable'),
      declineLabel: unavailable ? l.errandUnavailable : null,
      onDecline: unavailable ? () => _unavailable(context, e, acts, run) : null,
    );
  }

  String? _headroomLine(BuildContext context, WidgetRef ref, num? amount) {
    final snap = ref.watch(budgetControllerProvider).snapshot;
    final spendable = ref.watch(budgetControllerProvider).spendable;
    final h = approvalHeadroom(
      amount: amount ?? 0,
      available: spendable,
      daysLeft: snap?.daysLeft,
    );
    if (snap == null || h == null) return null;
    final l = context.l10n;
    final cur = currencyLabel(
      snap.currency,
      arabic: Localizations.localeOf(context).languageCode == 'ar',
    );
    final fmt = NumberFormat('#,##0.##', 'en');
    if (h.after < 0) return l.errandHeadroomOver(fmt.format(-h.after), cur);
    final d = h.daysLeft;
    return d == null
        ? l.errandHeadroomLeftNoDays(fmt.format(h.after), cur)
        : l.errandHeadroomLeft(fmt.format(h.after), cur, d);
  }

  void _unavailable(
    BuildContext context,
    Errand e,
    ErrandActions acts,
    Future<void> Function(Future<String?>) run,
  ) {
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => _UnavailableSheet(
          onSubmit: (alt) {
            Navigator.of(context).pop();
            unawaited(run(acts.unavailable(e.id, alt: alt)));
          },
        ),
      ),
    );
  }

  void _bought(
    BuildContext context,
    Errand e,
    ErrandActions acts,
    Future<void> Function(Future<String?>) run,
  ) {
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => _BoughtSheet(
          errand: e,
          onSubmit: (amount, item, {required fromHouse}) {
            Navigator.of(context).pop();
            unawaited(
              run(
                acts.done(
                  e.id,
                  fromHouse: fromHouse,
                  amount: amount,
                  item: item,
                  qty: e.qty,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// The user-facing line for a server reason (or `offline`).
String errandReasonText(ZadL10n l, String reason) => switch (reason) {
  'no_house_money_holder' => l.errandErrNoHouseMoney,
  'not_accepted' => l.errandErrNotAccepted,
  'minor' => l.errandErrMinor,
  'store_down' || 'purchase_failed' => l.errandErrStore,
  'invalid_input' => l.errandErrInvalid,
  'not_found' => l.errandErrNotFound,
  'offline' => l.errandErrOffline,
  _ => l.errandFailed,
};

class _UnavailableSheet extends StatefulWidget {
  const new({required this.onSubmit});

  final void Function(String? alt) onSubmit;

  @override
  State<_UnavailableSheet> createState() => _UnavailableSheetState();
}

class _UnavailableSheetState extends State<_UnavailableSheet> {
  final _alt = TextEditingController();

  @override
  void dispose() {
    _alt.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          TextField(
            key: const ValueKey<String>('errand-alt'),
            controller: _alt,
            maxLength: 80,
            decoration: InputDecoration(labelText: l.errandAltHint),
          ),
          const SizedBox(height: 12),
          FilledButton(
            key: const ValueKey<String>('errand-unavailable-send'),
            onPressed: () {
              final t = _alt.text.trim();
              widget.onSubmit(t.isEmpty ? null : t);
            },
            child: Text(l.errandSubmit),
          ),
        ],
      ),
    );
  }
}

class _BoughtSheet extends StatefulWidget {
  const new({required this.errand, required this.onSubmit});

  final Errand errand;
  final void Function(num amount, String item, {required bool fromHouse})
  onSubmit;

  @override
  State<_BoughtSheet> createState() => _BoughtSheetState();
}

class _BoughtSheetState extends State<_BoughtSheet> {
  late final _amount = TextEditingController();
  late final _item = TextEditingController(
    text: widget.errand.item ?? widget.errand.text,
  );

  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _item.dispose();
    super.dispose();
  }

  void _go(bool fromHouse) {
    final amount = num.tryParse(_amount.text.trim());
    final item = _item.text.trim();
    final bad = amount == null || amount <= 0 || amount > 1000000
        ? context.l10n.errandErrAmount
        : item.isEmpty
        ? context.l10n.errandErrItem
        : null;
    setState(() => _error = bad);
    if (bad != null || amount == null) return;
    widget.onSubmit(amount, item, fromHouse: fromHouse);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          TextField(
            key: const ValueKey<String>('errand-amount'),
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: l.errandAmount),
          ),
          TextField(
            key: const ValueKey<String>('errand-item'),
            controller: _item,
            decoration: InputDecoration(labelText: l.errandItem),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _error!,
                key: const ValueKey<String>('errand-error'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: FilledButton(
                  key: const ValueKey<String>('errand-own'),
                  onPressed: () => _go(false),
                  child: Text(l.errandOwn),
                ),
              ),
              if (widget.errand.status != 'approval_declined') ...<Widget>[
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    key: const ValueKey<String>('errand-house'),
                    onPressed: () => _go(true),
                    child: Text(l.errandHouse),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
