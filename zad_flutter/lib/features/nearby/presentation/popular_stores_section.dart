/// «Popular stores» in the account's country, on the deals page. Each tile
/// opens the store's home page in the external browser through
/// [commissionUrl]; Amazon opens the way every Amazon link does.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/nearby/data/popular_stores_repository.dart';
import 'package:zad/features/nearby/domain/popular_stores.dart';
import 'package:zad/shared/affiliate/data/affiliate_repository.dart';
import 'package:zad/shared/affiliate/domain/affiliate.dart';

/// The section for [country]; an empty state when the country has none.
class PopularStoresSection extends ConsumerWidget {
  /// Creates the section.
  const new({required this.country, super.key});

  /// The account's country (the deals page's own).
  final String country;

  Future<void> _open(WidgetRef ref, PopularStore s) async {
    final safe = commissionUrl(s.url, country);
    if (safe == null) return;
    if (isAmazonUrl(safe)) {
      await openAmazonLink(s.url, ref: ref, sourceScreen: 'popular_stores');
      return;
    }
    try {
      await launchUrl(Uri.parse(safe), mode: LaunchMode.externalApplication);
    } on Object catch (e) {
      debugPrint('popular store not opened: $e');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final stores = ref.watch(popularStoresProvider(country)).value;
    if (stores == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SizedBox(height: ZadSpacing.md),
        Text(l.popularStoresHeader, style: ZadType.titleSmall),
        const SizedBox(height: ZadSpacing.sm),
        if (stores.isEmpty)
          Text(
            l.popularStoresEmpty,
            style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
          )
        else
          Wrap(
            spacing: ZadSpacing.sm,
            runSpacing: ZadSpacing.sm,
            children: <Widget>[
              for (final s in stores)
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: ActionChip(
                    avatar: const Icon(Icons.storefront_outlined, size: 18),
                    label: Text(s.name),
                    tooltip: l.popularStoresOpen(s.name),
                    onPressed: () => _open(ref, s),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
