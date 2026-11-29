/// «متجري» on home: one chip per store category, each opening the account's
/// own Amazon store (tagged search) so a purchase earns the associate tag.
///
/// Owner (2026-11-29): the affiliate section was too hidden. The chips are a
/// fixed set (clothes, home items, ...): the server exposes no per-category
/// shortage field for the store's categories (the pantry's are grocery ones),
/// so there is nothing to order them by. Not for kids, not in emergency mode,
/// and nothing at all when the store has no tag (a link that earns nothing).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/affiliate/data/affiliate_repository.dart';
import 'package:zad/shared/affiliate/domain/affiliate.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/modes/application/modes_controller.dart';

/// Opens [url]; false when nothing could (offline, no browser).
typedef StoreLinkOpener = Future<bool> Function(String url);

/// The opener the chips use; tests replace it.
final storeLinkOpenerProvider = Provider<StoreLinkOpener>(
  (ref) => (url) async {
    try {
      await openAmazonLink(url);
      return true;
    } on Object {
      return false;
    }
  },
);

/// The chips' labels, in order. The label is also the search term.
List<String> _categories(BuildContext context) {
  final l = context.l10n;
  return <String>[
    l.storeChipClothes,
    l.storeChipHome,
    l.storeChipKitchen,
    l.storeChipElectronics,
    l.storeChipBeauty,
    l.storeChipKids,
    l.storeChipGrocery,
  ];
}

/// The «متجري» strip.
class HomeStoreChips extends ConsumerWidget {
  /// Creates the strip.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(kidsModeActiveProvider) ||
        ref.watch(modesControllerProvider.select((v) => v.broke != null))) {
      return const SizedBox.shrink();
    }
    final country = ref.watch(accountCountryProvider);
    // No tag, no commission: show nothing rather than a store link that
    // earns nothing.
    if (amazonTagFor(country).trim().isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: ZadSpacing.lg),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: ZadColors.surface,
          borderRadius: BorderRadius.circular(ZadRadii.card),
          border: Border.all(color: ZadColors.outline.withValues(alpha: 0.4)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: ZadSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      context.l10n.storeTitle,
                      style: ZadType.titleMedium.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: ZadSpacing.xs),
                    Text(
                      context.l10n.storeSubtitle,
                      style: ZadType.bodySmall.copyWith(
                        color: ZadColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: ZadSpacing.md),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.lg),
                child: Row(
                  children: <Widget>[
                    for (final c in _categories(context)) ...<Widget>[
                      Semantics(
                        button: true,
                        label: context.l10n.storeChipLabel(c),
                        excludeSemantics: true,
                        child: ActionChip(
                          label: Text(c),
                          materialTapTargetSize: MaterialTapTargetSize.padded,
                          onPressed: () => unawaited(
                            _open(context, ref, amazonSuggestUrl(c, country)),
                          ),
                        ),
                      ),
                      const SizedBox(width: ZadSpacing.sm),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  ZadSpacing.lg,
                  ZadSpacing.sm,
                  ZadSpacing.lg,
                  0,
                ),
                child: Text(
                  context.l10n.storeDisclosure,
                  style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _open(BuildContext context, WidgetRef ref, String url) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final message = context.l10n.storeOpenError;
    final ok = await ref.read(storeLinkOpenerProvider)(url);
    if (!ok) messenger?.showSnackBar(SnackBar(content: Text(message)));
  }
}
