/// «النهارده في بيتك»: what asks for the customer today, as one card:
/// what the home is short of, each medicine's next dose, every subscription
/// by its next renewal (with its amount). Each row opens its own world; with
/// nothing due the card says so.
/// It reads the controllers those worlds read and fetches nothing itself.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat, NumberFormat;
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_empty_state.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/home/application/home_lead.dart';
import 'package:zad/features/home/presentation/glance_cards.dart'
    show canTakeAt, nextDoseOf;
import 'package:zad/features/home/presentation/home_needs.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/inventory/presentation/item_photo.dart';
import 'package:zad/shared/navigation/destinations.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/pharmacy/application/pharmacy_controller.dart';
import 'package:zad/shared/pharmacy/domain/dose_slot.dart';
import 'package:zad/shared/subscriptions/application/subscriptions_controller.dart';
import 'package:zad/shared/subscriptions/domain/subscription.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';
import 'package:zad/shared/worlds/world_card.dart';
import 'package:zad/shared/worlds/world_row.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// One thing that asks for the customer today.
class HomeTodayItem {
  /// Creates the item.
  const new({
    required this.world,
    required this.art,
    required this.title,
    required this.line,
    required this.onTap,
    this.photoOf,
    this.urgent = false,
    this.amount,
  });

  /// The world it belongs to.
  final ZadWorld world;

  /// The drawing, used when there is no item photo.
  final ZadIconArt art;

  /// Its name.
  final String title;

  /// When, or how many.
  final String line;

  /// Opens its world.
  final VoidCallback onTap;

  /// The household item whose photo to show.
  final String? photoOf;

  /// Whether it is due now.
  final bool urgent;

  /// The money it takes.
  final String? amount;
}

/// Today's items: what to buy, each medicine's next dose, the renewals.
List<HomeTodayItem> homeTodayItems(BuildContext context, WidgetRef ref) {
  final l10n = context.l10n;
  final now = ref.read(nowProvider)();
  final toBuy = ref.watch(homeNeedsProvider);
  final doseSlots = ref.watch(
    pharmacyControllerProvider.select((v) => v.today),
  );
  final subs = ref.watch(subscriptionsControllerProvider);

  // One row per medicine: its next dose still open today, soonest first.
  final slots = <DoseSlot>[...doseSlots]
    ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
  final doses = <DoseSlot>[];
  final seen = <String>{};
  for (final slot in slots) {
    if (!seen.add(slot.medicine.id)) continue;
    final next = nextDoseOf(
      slots.where((s) => s.medicine.id == slot.medicine.id).toList(),
      now,
    );
    if (next != null) doses.add(next);
  }
  doses.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));

  // Every active subscription by its next renewal; rows with no readable
  // date go last.
  final renewals =
      <(Subscription, int?)>[
        for (final s in subs.active)
          (s, s.nextRenewalFrom(subs.today)?.difference(subs.today).inDays),
      ]..sort((a, b) {
        if (a.$2 == null || b.$2 == null) {
          return a.$2 == null ? (b.$2 == null ? 0 : 1) : -1;
        }
        return a.$2!.compareTo(b.$2!);
      });
  final currency = ref.watch(
    budgetControllerProvider.select((v) => v.snapshot?.currency ?? ''),
  );

  return <HomeTodayItem>[
    if (toBuy.isNotEmpty)
      HomeTodayItem(
        world: ZadWorld.shop,
        art: ZadIconArt.cart,
        photoOf: toBuy.first,
        title: l10n.homeWidgetShortages,
        line: l10n.homeTodayShortSub(toBuy.first, toBuy.length),
        onTap: () =>
            ZadScreens.showHouseholdSection(context, HouseholdSection.shopping),
      ),
    for (final d in doses)
      HomeTodayItem(
        world: ZadWorld.ph,
        art: ZadIconArt.pill,
        title: d.medicine.name,
        line: canTakeAt(d, now) && d.stateAt(now) == DoseState.due
            ? l10n.homeCareDoseNow
            : l10n.homeCareDoseAt(
                DateFormat.jm(context.dateLocale)
                    .format(DateTime(2000, 1, 1, d.time.hour, d.time.minute)),
              ),
        urgent: d.stateAt(now) == DoseState.due,
        onTap: () =>
            ZadScreens.showHouseholdSection(context, HouseholdSection.pharmacy),
      ),
    for (final (sub, days) in renewals)
      HomeTodayItem(
        world: ZadWorld.subs,
        art: ZadIconArt.repeat,
        title: sub.title,
        line: switch (days) {
          null => '',
          <= 0 => l10n.homeCareRenewsToday,
          1 => l10n.homeCareRenewsTomorrow,
          final d => l10n.homeCareRenewsInDays(d),
        },
        urgent: days != null && days <= 1,
        amount: '${NumberFormat('#,##0.##', 'en').format(sub.amount)} $currency'
            .trim(),
        onTap: () => ZadScreens.showSubscriptionsScreen(context),
      ),
  ];
}

/// The one item to lead with, or null on a calm day. With a server card
/// ([leadKind]) it is that kind's item or none, never another kind's.
HomeTodayItem? homeNowItem(List<HomeTodayItem> items, {String? leadKind}) {
  final world = switch (leadKind) {
    'dose' => ZadWorld.ph,
    'shortage' => ZadWorld.shop,
    _ => null,
  };
  for (final item in items) {
    if (leadKind == null ? item.urgent : item.world == world) return item;
  }
  return null;
}

/// The card.
class HomeTodayCard extends ConsumerWidget {
  /// Creates the card.
  const new({this.skipNow = false, super.key});

  /// Leaves out the item `HomeNowCard` already leads with.
  final bool skipNow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final all = homeTodayItems(context, ref);
    final now = skipNow
        ? homeNowItem(all, leadKind: ref.watch(homeLeadProvider)?.kind)
        : null;
    final rows = <Widget>[
      for (final item in all)
        if (!identical(item, now)) HomeTodayRow(item),
    ];
    // Everything there was is already in the card above.
    if (rows.isEmpty && now != null) return const SizedBox.shrink();

    return ZadWorldCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            l10n.homeTodayTitle,
            style: ZadType.titleMedium.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: ZadSpacing.sm),
          if (rows.isEmpty)
            ZadEmptyState(
              icon: Icons.check_circle_outline_rounded,
              // Drawn in the shared halo (ZadHeroArt) by the empty state.
              art: ZadArt.icon(ZadIconArt.sun, size: 64),
              title: l10n.homeTodayEmpty,
              message: l10n.homeTodayEmptyHint,
            )
          else
            for (var i = 0; i < rows.length; i++) ...<Widget>[
              if (i > 0) const ZadWorldDivider(),
              rows[i],
            ],
        ],
      ),
    );
  }
}

/// One item as a row.
class HomeTodayRow extends StatelessWidget {
  /// Creates the row of [item].
  const new(this.item, {super.key});

  /// What the row is about.
  final HomeTodayItem item;

  @override
  Widget build(BuildContext context) {
    final HomeTodayItem(:world, :art, :photoOf, :title, :line, :amount) = item;
    return ZadWorldRow(
      // A picture tile: the item's own photo when the row is about an item
      // (the drawing while it has none), the world's drawing otherwise.
      leading: ZadWorldTile(
        color: world.color,
        size: 52,
        child: photoOf == null
            ? ZadArt.icon(art, size: 32)
            : ClipRRect(
                borderRadius: BorderRadius.circular(ZadRadii.chip),
                child: ZadItemPhoto(
                  photoOf,
                  width: 52,
                  height: 52,
                  placeholder: ZadArt.icon(art, size: 32),
                ),
              ),
      ),
      title: title,
      subtitle: line.isEmpty ? null : line,
      trailing: amount == null
          ? null
          : Text(
              amount,
              style: ZadType.labelMedium.copyWith(color: ZadColors.inkMuted),
            ),
      stateColor: item.urgent ? ZadColors.terracottaRust : world.color,
      onTap: () => unawaited(Future<void>.sync(item.onTap)),
    );
  }
}
