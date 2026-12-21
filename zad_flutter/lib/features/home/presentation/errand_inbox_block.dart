/// The family requests waiting on this member, as cards on Home.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/zad_look.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/home/data/errand_inbox.dart';
import 'package:zad/features/home/presentation/zad_request_card.dart';

/// One card per open request; draws nothing while loading, on error or empty.
class ErrandInboxBlock extends ConsumerWidget {
  /// Creates the block.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(errandInboxProvider).value ?? const <Errand>[];
    if (list.isEmpty) return const SizedBox.shrink();
    final tokens = zadLookTokens(kDefaultZadLook);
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
            .showSnackBar(SnackBar(content: Text(l.errandFailed)));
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
        status: l.errandApproveAsk(e.toAlias, '${e.houseAmount ?? ''}'),
        acceptLabel: l.errandApprove,
        onAccept: () => run(acts.approve(e.id, ok: true)),
        declineLabel: l.errandReject,
        onDecline: () => run(acts.approve(e.id, ok: false)),
      );
    }
    final buy =
        e.role == 'received' &&
        (e.status == 'accepted' || e.status == 'approval_declined');
    final status = switch (e.status) {
      'accepted' => l.errandStAccepted,
      'awaiting_approval' => l.errandStAwaitApproval,
      'approval_declined' => l.errandStApprovalDeclined,
      'done' => l.errandStDone,
      'declined' || 'expired' => l.errandStDeclined,
      _ => l.errandStWaiting,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ZadRequestCard(
          tokens: tokens,
          from: e.role == 'sent' ? e.toAlias : e.fromAlias,
          message: e.text,
          status: status,
        ),
        if (buy)
          TextButton(
            key: const ValueKey<String>('errand-bought'),
            onPressed: () => _bought(context, e, acts, run),
            child: Text(l.errandBought),
          ),
      ],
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

  @override
  void dispose() {
    _amount.dispose();
    _item.dispose();
    super.dispose();
  }

  void _go(bool fromHouse) {
    final amount = num.tryParse(_amount.text.trim());
    final item = _item.text.trim();
    if (amount == null || amount <= 0 || item.isEmpty) return;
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
