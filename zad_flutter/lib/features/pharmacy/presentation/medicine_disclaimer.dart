/// The fixed notice on every medicine and prescription result: it identifies
/// what is written, it recommends nothing, and Zad does not decide a treatment
/// or a purchase. Always visible, never behind a tap.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/components/zad_card.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';

/// The notice.
class MedicineDisclaimer extends StatelessWidget {
  /// Creates it.
  const new({super.key});

  @override
  Widget build(BuildContext context) => ZadCard(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(Icons.info_outline, size: 20, color: ZadColors.inkMuted),
        const SizedBox(width: ZadSpacing.sm),
        Expanded(
          child: Text(
            context.l10n.msDisclaimer,
            key: const ValueKey<String>('medicineDisclaimer'),
            style: ZadType.bodySmall,
          ),
        ),
      ],
    ),
  );
}
