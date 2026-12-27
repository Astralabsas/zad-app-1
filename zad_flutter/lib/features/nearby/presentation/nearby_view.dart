/// Shops near the customer, with what they need from each.
///
/// Distances from OpenStreetMap, not prices or offers — the screen says so,
/// as Kotlin's did, because a list titled "near you" beside a prices tab
/// invites the wrong reading.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/components/zad_card.dart';
import 'package:zad/core/design/components/zad_empty_state.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/nearby/application/nearby_controller.dart';
import 'package:zad/features/nearby/presentation/nearby_scene.dart';
import 'package:zad/shared/ads/application/interstitials.dart';
import 'package:zad/shared/ads/presentation/ad_slots.dart';
import 'package:zad/shared/ads/presentation/native_ad.dart';
import 'package:zad/shared/affiliate/domain/buy_item.dart';
import 'package:zad/shared/affiliate/presentation/amazon_named_buys.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/nearby/data/location_source.dart';
import 'package:zad/shared/nearby/domain/nearby.dart';
import 'package:zad/shared/places/presentation/location_disclosure.dart';
import 'package:zad/shared/worlds/art/art.dart';

/// The "near you" tab.
class NearbyList extends ConsumerStatefulWidget {
  /// Creates the tab.
  const new({this.header, super.key});

  /// Scrolls with the list, above it (the section's drawn street).
  final Widget? header;

  @override
  ConsumerState<NearbyList> createState() => _NearbyListState();
}

class _NearbyListState extends ConsumerState<NearbyList> {
  // Back from the phone's settings: read the switch again.
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () =>
          unawaited(ref.read(nearbyControllerProvider.notifier).recheck()),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _locate(NearbyController controller) async {
    await controller.locate(
      consent: (use) async => mounted && await discloseLocation(context, use),
    );
    if (!mounted) return;
    final v = ref.read(nearbyControllerProvider);
    if (v.error != null || v.noFix) return;
    final any =
        v.storesOf(StoreKind.supermarket).isNotEmpty ||
        v.storesOf(StoreKind.pharmacy).isNotEmpty;
    // A finished search that found shops is a natural break; the pacer and
    // kids mode decide if an ad shows.
    if (any) {
      unawaited(
        ref.read(interstitialsProvider).atBreak(InterstitialBreak.nearbyFound),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(nearbyControllerProvider);
    final controller = ref.read(nearbyControllerProvider.notifier);
    final markets = view.storesOf(StoreKind.supermarket);
    final pharmacies = view.storesOf(StoreKind.pharmacy);
    final blocked =
        view.access == LocationAccess.deniedForever ||
        view.access == LocationAccess.serviceOff;

    final found = markets.length + pharmacies.length;
    return Column(
      children: <Widget>[
        // Before the first search the start card is the only message.
        if (view.snapshot != null || blocked || view.isLocating)
          NearbyScene(
            phase: view.isLocating
                ? NearbyPhase.waiting
                : blocked || view.snapshot == null || found == 0
                ? NearbyPhase.empty
                : NearbyPhase.result,
            count: found,
          ),
        Expanded(
          child: CustomScrollView(
            slivers: <Widget>[
              if (widget.header case final header?)
                SliverToBoxAdapter(child: header),
              if (view.snapshot == null && (view.error != null || view.noFix))
                _Note(
                  text: view.noFix
                      ? context.l10n.nbyNoFix
                      : context.l10n.nbyStale,
                ),
              if (view.snapshot == null || blocked)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: switch (view.access) {
                    LocationAccess.deniedForever => ZadEmptyState(
                      icon: ZadIcons.location,
                      art: ZadArt.icon(ZadIconArt.pin, size: 64),
                      title: context.l10n.nbyBlockedTitle,
                      message: context.l10n.nbyBlockedBody,
                      tone: ZadEmptyTone.problem,
                      action: TextButton(
                        onPressed: () => unawaited(controller.openSettings()),
                        child: Text(context.l10n.placesOpenSettings),
                      ),
                    ),
                    LocationAccess.serviceOff => ZadEmptyState(
                      icon: ZadIcons.location,
                      art: ZadArt.icon(ZadIconArt.pin, size: 64),
                      title: context.l10n.nbyServiceOffTitle,
                      message: context.l10n.nbyServiceOffBody,
                      tone: ZadEmptyTone.waiting,
                      action: TextButton(
                        onPressed: () => unawaited(controller.openSettings()),
                        child: Text(context.l10n.nbyOpenLocationSettings),
                      ),
                    ),
                    _ => ZadEmptyState(
                      icon: ZadIcons.store,
                      art: ZadArt.icon(ZadIconArt.store, size: 64),
                      title: context.l10n.nbyStartTitle,
                      message: context.l10n.nbyStartBody,
                    ),
                  },
                )
              else ...<Widget>[
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    ZadSpacing.gutter,
                    ZadSpacing.sm,
                    ZadSpacing.gutter,
                    0,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: Wrap(
                      spacing: ZadSpacing.sm,
                      children: <Widget>[
                        for (final r in kNearbyRadii)
                          ChoiceChip(
                            label: Text(formatDistance(r, context.l10n)),
                            selected: view.radius == r,
                            onSelected: (_) => controller.setRadius(r),
                          ),
                      ],
                    ),
                  ),
                ),
                if (view.error != null || view.noFix)
                  _Note(
                    text: view.noFix
                        ? context.l10n.nbyNoFix
                        : context.l10n.nbyStale,
                  ),
                ..._group(
                  context.l10n,
                  context.l10n.nbySupermarkets,
                  markets,
                  view.onList.isEmpty
                      ? null
                      : context.l10n.nbyOnList(
                          view.onList.take(3).join(context.l10n.memListSep),
                        ),
                  view.radius,
                ),
                if (view.onList.isNotEmpty)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(
                      ZadSpacing.gutter,
                      ZadSpacing.sm,
                      ZadSpacing.gutter,
                      0,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: AmazonNamedBuys(
                        items: <BuyItem>[
                          for (final n in view.onList)
                            (name: n, category: null),
                        ],
                        sourceScreen: 'nearby',
                      ),
                    ),
                  ),
                // Between the two groups of shops, never inside one.
                const SliverPadding(
                  padding: EdgeInsets.symmetric(horizontal: ZadSpacing.gutter),
                  sliver: SliverToBoxAdapter(child: ZadNativeAd()),
                ),
                ..._group(
                  context.l10n,
                  context.l10n.nbyPharmacies,
                  pharmacies,
                  view.runningOut.isEmpty
                      ? null
                      : context.l10n.nbyRunningOut(
                          view.runningOut.take(3).join(context.l10n.memListSep),
                        ),
                  view.radius,
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    ZadSpacing.gutter,
                    ZadSpacing.sm,
                    ZadSpacing.gutter,
                    0,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: OutlinedButton.icon(
                      onPressed: () =>
                          unawaited(ZadScreens.showPharmacyRadar(context)),
                      icon: const Icon(ZadIcons.pharmacy),
                      label: Text(context.l10n.rxTitle),
                    ),
                  ),
                ),
                _Note(text: context.l10n.nbyDisclaimer, muted: true),
                const SliverPadding(
                  padding: EdgeInsets.symmetric(horizontal: ZadSpacing.gutter),
                  sliver: SliverToBoxAdapter(child: ZadPageEndAd()),
                ),
              ],
              const SliverToBoxAdapter(child: SizedBox(height: ZadSpacing.lg)),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            ZadSpacing.gutter,
            0,
            ZadSpacing.gutter,
            ZadSpacing.lg,
          ),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: view.isLocating
                  ? null
                  : () => unawaited(_locate(controller)),
              icon: view.isLocating
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(ZadIcons.location),
              label: Text(
                view.isLocating
                    ? context.l10n.nbyLocating
                    : view.snapshot == null
                    ? context.l10n.nbyLocate
                    : context.l10n.nbyRelocate,
              ),
            ),
          ),
        ),
      ],
    );
  }

  static List<Widget> _group(
    ZadL10n l,
    String title,
    List<StoreDistance> stores,
    String? hint,
    int radius,
  ) => <Widget>[
    SliverPadding(
      padding: const EdgeInsets.fromLTRB(
        ZadSpacing.gutter,
        ZadSpacing.xl,
        ZadSpacing.gutter,
        ZadSpacing.sm,
      ),
      sliver: SliverToBoxAdapter(
        child: Text(
          title,
          style: ZadType.labelMedium.copyWith(color: ZadColors.inkMuted),
        ),
      ),
    ),
    if (stores.isEmpty)
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.gutter),
        sliver: SliverToBoxAdapter(
          child: Text(
            l.nbyNoneInRange(formatDistance(radius, l)),
            style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
          ),
        ),
      )
    else
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.gutter),
        sliver: SliverList.separated(
          itemCount: stores.length,
          separatorBuilder: (_, _) => const SizedBox(height: ZadSpacing.sm),
          itemBuilder: (_, i) => _StoreCard(
            store: stores[i],
            // Said once, beside the nearest, not on every card.
            hint: i == 0 ? hint : null,
          ),
        ),
      ),
  ];
}

class _StoreCard extends StatelessWidget {
  const new({required this.store, this.hint});

  final StoreDistance store;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final pharmacy = store.store.kind == StoreKind.pharmacy;
    final accent = pharmacy ? ZadColors.terracottaRust : ZadColors.green700;
    return ZadCard(
      child: Row(
        children: <Widget>[
          DecoratedBox(
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.10),
              shape: BoxShape.circle,
            ),
            child: Padding(
              padding: const EdgeInsets.all(ZadSpacing.md),
              child: Icon(
                pharmacy ? ZadIcons.pharmacy : ZadIcons.store,
                size: 20,
                color: accent,
              ),
            ),
          ),
          const SizedBox(width: ZadSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(store.store.name, style: ZadType.titleSmall),
                const SizedBox(height: ZadSpacing.xs),
                Text(
                  formatDistance(store.metres, context.l10n),
                  style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
                ),
                if (hint case final h?) ...<Widget>[
                  const SizedBox(height: ZadSpacing.xs),
                  Text(h, style: ZadType.labelSmall.copyWith(color: accent)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const new({required this.text, this.muted = false});

  final String text;
  final bool muted;

  @override
  Widget build(BuildContext context) => SliverPadding(
    padding: const EdgeInsets.fromLTRB(
      ZadSpacing.gutter,
      ZadSpacing.lg,
      ZadSpacing.gutter,
      0,
    ),
    sliver: SliverToBoxAdapter(
      child: Text(
        text,
        style: ZadType.labelSmall.copyWith(
          color: muted ? ZadColors.inkMuted : ZadColors.terracottaRust,
        ),
      ),
    ),
  );
}
