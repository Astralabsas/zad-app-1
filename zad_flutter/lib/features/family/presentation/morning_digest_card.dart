/// «موجز الصبح» (E8.2): today's or yesterday's digest, for any member. Read
/// only: the cron writes the row, the policy lets each member read their own.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_card.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/family/application/morning_digest_provider.dart';

/// The card, or nothing at all: while loading, on a failed read, with no row,
/// or with an old one.
class MorningDigestCard extends ConsumerWidget {
  /// Creates the card.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final digest = ref.watch(morningDigestProvider).value;
    final age = digest?.ageInDays(ref.read(nowProvider)());
    if (digest == null || (age != 0 && age != 1)) {
      return const SizedBox.shrink();
    }
    final l = context.l10n;
    return Padding(
      key: const ValueKey<String>('morning-digest-card'),
      padding: const EdgeInsets.only(bottom: ZadSpacing.md),
      child: ZadCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(l.morningDigestTitle, style: ZadType.titleSmall),
                ),
                Text(
                  age == 0 ? l.morningDigestToday : l.morningDigestYesterday,
                  style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
                ),
              ],
            ),
            const SizedBox(height: ZadSpacing.xs),
            // The server writes these lines in Arabic in every locale.
            Text(
              digest.body,
              textDirection: TextDirection.rtl,
              style: ZadType.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}
