/// «ماتسجلش — حاول تاني»: the writes the outbox gave up on, shown on the
/// screen they belong to (R14), with retry and discard.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/data/sync/outbox_entry.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';

/// Which outbox kinds each list screen owns.
abstract final class DeadLetterKinds {
  /// Transactions.
  static const Set<String> transactions = <String>{
    OutboxKind.insertTransaction,
    OutboxKind.updateTransaction,
    OutboxKind.deleteTransaction,
  };

  /// Shopping list.
  static const Set<String> shopping = <String>{
    OutboxKind.upsertShoppingItem,
    OutboxKind.deleteShoppingItem,
  };

  /// Pantry.
  static const Set<String> pantry = <String>{
    OutboxKind.upsertInventory,
    OutboxKind.commitInventoryIntent,
    OutboxKind.deleteInventory,
  };

  /// Pharmacy.
  static const Set<String> pharmacy = <String>{
    OutboxKind.upsertPharmacyItem,
    OutboxKind.confirmPharmacyQuantity,
    OutboxKind.deletePharmacyItem,
    OutboxKind.logPharmacyDose,
    OutboxKind.restockPharmacyItem,
  };

  /// Appointments.
  static const Set<String> appointments = <String>{
    OutboxKind.addAppointment,
    OutboxKind.setAppointmentStatus,
    OutboxKind.deleteAppointment,
  };
}

/// One row per failed write of [kinds]; nothing when there are none.
class DeadLettersBanner extends ConsumerWidget {
  /// Creates the banner.
  const new({required this.kinds, super.key});

  /// The kinds this screen owns.
  final Set<String> kinds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final mine = <OutboxEntry>[
      for (final e
          in ref.watch(deadLettersProvider).value ?? const <OutboxEntry>[])
        if (kinds.contains(e.kind)) e,
    ];
    if (mine.isEmpty) return const SizedBox.shrink();
    return Column(
      children: <Widget>[
        for (final e in mine)
          Container(
            key: ValueKey<String>('dead-${e.id}'),
            margin: const EdgeInsets.only(bottom: ZadSpacing.sm),
            padding: const EdgeInsets.symmetric(
              horizontal: ZadSpacing.md,
              vertical: ZadSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: ZadColors.terracottaRust.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    l.deadLetterTitle,
                    style: ZadType.labelMedium.copyWith(
                      color: ZadColors.terracottaRust,
                    ),
                  ),
                ),
                // Same entry, same id and payload: the server's idempotency
                // key is unchanged, so a retry cannot double the write.
                TextButton(
                  onPressed: () async {
                    final outbox = ref.read(outboxProvider);
                    await outbox.retryDead(e.id);
                    await outbox.flush();
                  },
                  child: Text(l.deadLetterRetry),
                ),
                TextButton(
                  onPressed: () => ref.read(outboxProvider).discard(e.id),
                  child: Text(l.deadLetterDiscard),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
