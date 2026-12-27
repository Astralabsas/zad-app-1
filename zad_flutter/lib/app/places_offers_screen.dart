/// «أماكني وعروضي» — one page for what used to be three («أماكني»,
/// «عروضي» and «العروض والمحلات القريبة»). Each thing is on it once:
///
/// * «أماكني» — street alerts, place reminders, outings and habits.
/// * «عروضي» — the offers from notifications, the partner coupons, and the
///   store deals and discount codes Zad found.
/// * «المحلات القريبة» — supermarkets and pharmacies by distance.
///
/// It lives in app/ because it puts three features side by side.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/nearby/presentation/deals_view.dart';
import 'package:zad/features/nearby/presentation/nearby_view.dart';
import 'package:zad/features/offers/application/offers_controller.dart';
import 'package:zad/features/offers/presentation/offers_screen.dart';
import 'package:zad/features/places/presentation/my_places_screen.dart';

/// The page's sections, in tab order.
enum PlacesOffersSection {
  /// «أماكني».
  places,

  /// «عروضي».
  offers,

  /// «المحلات القريبة».
  nearby,
}

/// Opens the page on [section].
Future<void> showPlacesOffers(
  BuildContext context,
  PlacesOffersSection section,
) => Navigator.of(context).push<void>(
  MaterialPageRoute<void>(builder: (_) => PlacesOffersScreen(section: section)),
);

/// The page.
class PlacesOffersScreen extends StatelessWidget {
  /// Creates the page, open on [section].
  const new({this.section = PlacesOffersSection.places, super.key});

  /// The tab it opens on.
  final PlacesOffersSection section;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return DecoratedBox(
      decoration: BoxDecoration(gradient: ZadColors.canvas),
      child: DefaultTabController(
        length: PlacesOffersSection.values.length,
        initialIndex: section.index,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(title: Text(l.placesOffersTitle)),
          body: const TabBarView(
            children: <Widget>[MyPlacesSection(), _Offers(), NearbyList()],
          ),
          // The tabs sit in the thumb zone.
          bottomNavigationBar: Material(
            color: ZadColors.surface,
            child: SafeArea(
              top: false,
              child: TabBar(
                indicator: UnderlineTabIndicator(
                  borderSide: BorderSide(
                    width: 3,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  borderRadius: const BorderRadius.all(Radius.circular(3)),
                  insets: const EdgeInsets.only(bottom: ZadSpacing.xs),
                ),
                dividerHeight: 0,
                labelPadding: const EdgeInsets.symmetric(
                  horizontal: ZadSpacing.xs,
                ),
                tabs: <Widget>[
                  for (final label in <String>[
                    l.placesTabMine,
                    l.worldLabelOffers,
                    l.dealsTabNearby,
                  ])
                    Tab(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(label),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The offers, with the deals under them; a code both carry shows once.
class _Offers extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offers = ref.watch(offersControllerProvider);
    final now = ref.watch(nowProvider)();
    return DealsView(
      shown: <DealCodeKey>{
        for (final o in offers.mine.followedBy(offers.partner))
          if (o.liveAt(now))
            if (o.code case final code?) dealCodeKey(o.store, code),
      },
      builder: (_, deals) => OffersSection(
        extra: (
          cards: deals.cards,
          count: deals.count,
          loading: deals.loading,
          failed: deals.failed,
          reload: deals.reload,
        ),
      ),
    );
  }
}
