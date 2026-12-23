/// «مين يدفع من فلوس البيت»: the adults who may pay for an errand from the
/// house's money, each with a switch.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:zad/core/design/components/zad_card.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/family/data/house_money_remote.dart';
import 'package:zad/shared/family/domain/family.dart';

Duration? _noRetry(int count, Object error) => null;

final FutureProviderFamily<List<HouseMoneyHolder>, String> _holders =
    FutureProvider.autoDispose.family<List<HouseMoneyHolder>, String>(
      (ref, familyId) => ref.watch(houseMoneyRemoteProvider).holders(familyId),
      retry: _noRetry,
    );

/// The card.
class HouseMoneyCard extends ConsumerStatefulWidget {
  /// Creates the card for the signed-in [userId].
  const new({required this.family, required this.userId, super.key});

  /// The family.
  final Family family;

  /// The signed-in account.
  final String? userId;

  @override
  ConsumerState<HouseMoneyCard> createState() => _HouseMoneyCardState();
}

class _HouseMoneyCardState extends ConsumerState<HouseMoneyCard> {
  bool _busy = false;

  Future<void> _set(String userId, {required bool on}) async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    var text = l.houseMoneySaved;
    try {
      await ref.read(houseMoneyRemoteProvider).set(userId, on: on);
    } on Object {
      text = l.houseMoneyFailed;
    }
    messenger.showSnackBar(SnackBar(content: Text(text)));
    if (!mounted) return;
    setState(() => _busy = false);
    ref.invalidate(_holders);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final me = widget.userId;
    final muted = ZadType.bodySmall.copyWith(color: ZadColors.inkMuted);
    final value = ref.watch(_holders(widget.family.id));
    final holders = value.value ?? const <HouseMoneyHolder>[];
    HouseMoneyHolder? held(String id) =>
        holders.where((h) => h.userId == id).firstOrNull;

    // The server's own rule, so a switch it would refuse is not offered.
    bool allowed(String id) {
      final row = held(id);
      if (row != null) return id == me || row.grantedBy == me;
      return me != null && (held(me) != null || (holders.isEmpty && id == me));
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: ZadSpacing.lg),
      child: ZadCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(l.houseMoneyTitle, style: ZadType.titleSmall),
            const SizedBox(height: ZadSpacing.xs),
            Text(l.houseMoneyNote, style: muted),
            if (value.hasError) ...<Widget>[
              Text(l.trackLoadFailed, style: muted),
              TextButton(
                onPressed: () => ref.invalidate(_holders),
                child: Text(l.stockSignalsRetry),
              ),
            ] else if (!value.hasValue)
              const LinearProgressIndicator()
            else
              for (final m in widget.family.members)
                if (m.userId.isNotEmpty &&
                    m.role != FamilyRole.child &&
                    !m.childMode)
                  Material(
                    type: MaterialType.transparency,
                    child: SwitchListTile(
                      key: ValueKey<String>('house-money-${m.userId}'),
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        m.alias.isEmpty ? l.notifShareSomeone : m.alias,
                      ),
                      value: held(m.userId) != null,
                      onChanged: _busy || !allowed(m.userId)
                          ? null
                          : (on) => unawaited(_set(m.userId, on: on)),
                    ),
                  ),
          ],
        ),
      ),
    );
  }
}
