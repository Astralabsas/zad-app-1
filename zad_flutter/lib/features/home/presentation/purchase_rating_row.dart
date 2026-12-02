/// E28-11: after a purchase item is confirmed, one tap says how it went —
/// ضروري / شهوة أو اشتريته صدفة / ما عجبنيش. Written through the one door as
/// `purchase.rated`; never blocks the confirmation, and can be dismissed.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:zad/core/data/commit_my_intent.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';

/// Writes one rating. Overridden in tests.
typedef PurchaseRatingWriter =
    Future<void> Function(String itemName, String rating);

/// The real writer: `purchase.rated` with a fresh client event id.
final purchaseRatingWriterProvider = Provider<PurchaseRatingWriter>((ref) {
  return (itemName, rating) async {
    await commitMyIntent(
      ref.read(supabaseClientProvider),
      kind: 'purchase.rated',
      clientEventId: const Uuid().v4(),
      payload: <String, dynamic>{'item_name': itemName, 'rating': rating},
    );
  };
});

/// The three-choice row. Renders nothing for a blank [itemName].
class PurchaseRatingRow extends ConsumerStatefulWidget {
  /// Creates the row.
  const new({
    required this.itemName,
    this.onClose,
    super.key = const ValueKey<String>('purchase_rating_row'),
  });

  /// The purchased item.
  final String itemName;

  /// Called after a rating was saved or the row was dismissed.
  final VoidCallback? onClose;

  @override
  ConsumerState<PurchaseRatingRow> createState() => _PurchaseRatingRowState();
}

class _PurchaseRatingRowState extends ConsumerState<PurchaseRatingRow> {
  bool _busy = false;
  bool _closed = false;

  Future<void> _rate(String rating) async {
    if (_busy) return;
    final l = context.l10n;
    final messenger = ScaffoldMessenger.maybeOf(context);
    setState(() => _busy = true);
    try {
      await ref.read(purchaseRatingWriterProvider)(
        widget.itemName.trim(),
        rating,
      );
      if (!mounted) return;
      messenger?.showSnackBar(
        SnackBar(content: Text(l.purchaseRatingSaved)),
      );
      _close();
    } on Object catch (e) {
      debugPrint('purchase rating failed: $e');
      messenger?.showSnackBar(
        SnackBar(content: Text(l.purchaseRatingFailed)),
      );
      if (mounted) setState(() => _busy = false);
    }
  }

  void _close() {
    setState(() => _closed = true);
    widget.onClose?.call();
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.itemName.trim();
    if (name.isEmpty || _closed) return const SizedBox.shrink();
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    Widget choice(String key, String rating, String label) => ActionChip(
      key: ValueKey<String>('purchase_rating_$key'),
      label: Text(label),
      onPressed: _busy ? null : () => unawaited(_rate(rating)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                l.purchaseRatingTitle(name),
                style: ZadType.labelMedium.copyWith(
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurface,
                ),
              ),
            ),
            TextButton(
              key: const ValueKey<String>('purchase_rating_dismiss'),
              onPressed: _busy ? null : _close,
              child: Text(l.purchaseRatingDismiss),
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: <Widget>[
            choice('necessary', 'necessary', l.purchaseRatingNecessary),
            choice('impulse', 'impulse', l.purchaseRatingImpulse),
            choice('disliked', 'disliked', l.purchaseRatingDisliked),
          ],
        ),
      ],
    );
  }
}
