/// The offers section of «أماكني وعروضي»: every offer that is running for
/// the customer in one world — the discounts their own notifications carried,
/// the partner coupons for the account's country, then whatever the host adds
/// under them (the deals Zad found). A code is one tap to copy; an offer with
/// a link opens it. Nothing here calls a model and nothing is written: the
/// server fills the tables.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:url_launcher/url_launcher.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_art_loading.dart';
import 'package:zad/core/design/components/zad_empty_state.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/offers/application/offers_controller.dart';
import 'package:zad/features/offers/domain/offers.dart';
import 'package:zad/features/offers/presentation/offers_scene.dart';
import 'package:zad/shared/affiliate/data/affiliate_repository.dart';
import 'package:zad/shared/affiliate/domain/affiliate.dart';
import 'package:zad/shared/budget/application/display_currency.dart';
import 'package:zad/shared/worlds/art/art.dart';
import 'package:zad/shared/worlds/world_card.dart';
import 'package:zad/shared/worlds/world_row.dart';
import 'package:zad/shared/worlds/world_scaffold.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// What the host adds under the offers.
typedef OffersExtra = ({
  List<Widget> cards,
  int count,
  bool loading,
  bool failed,
  Future<void> Function() reload,
});

/// The section: the world over the controller's state.
class OffersSection extends ConsumerWidget {
  /// Creates the section.
  const new({this.extra, super.key});

  /// The host's cards under the offers.
  final OffersExtra? extra;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(offersControllerProvider);
    return OffersWorld(
      partner: s.partner,
      mine: s.mine,
      loading: s.loading,
      now: ref.watch(nowProvider)(),
      extra: extra,
      showBack: false,
      onRefresh: () async {
        await Future.wait(<Future<void>>[
          ref.read(offersControllerProvider.notifier).refresh(),
          ?extra?.reload(),
        ]);
      },
      onOpenLink: (url) => unawaited(_open(context, ref, url)),
    );
  }

  Future<void> _open(BuildContext context, WidgetRef ref, String url) async {
    // Amazon through the commission gate (the app, our tag, the click).
    if (isAmazonUrl(url)) {
      await openAmazonLink(url, ref: ref, sourceScreen: 'offers');
      return;
    }
    if (isSheinUrl(url)) logShopClick(ref, 'shein_offers');
    final messenger = ScaffoldMessenger.maybeOf(context);
    final failed = context.l10n.offersOpenFailed;
    try {
      if (await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } on Object catch (e) {
      debugPrint('offer link failed: $e');
    }
    messenger?.showSnackBar(SnackBar(content: Text(failed)));
  }
}

/// The world over plain data, so a test can feed it directly.
class OffersWorld extends StatelessWidget {
  /// Creates the world.
  const new({
    required this.partner,
    required this.mine,
    required this.loading,
    required this.now,
    required this.onRefresh,
    required this.onOpenLink,
    this.extra,
    this.showBack,
    super.key,
  });

  /// Partner offers for the account's country.
  final List<Offer> partner;

  /// Offers from the customer's own notifications.
  final List<Offer> mine;

  /// No answer yet.
  final bool loading;

  /// The clock.
  final DateTime now;

  /// Pull-to-refresh.
  final Future<void> Function() onRefresh;

  /// The host's cards under the offers.
  final OffersExtra? extra;

  /// The scaffold's back button; null shows it when the route can pop.
  final bool? showBack;

  /// An offer with a link was tapped.
  final void Function(String url) onOpenLink;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final liveMine = mine.where((o) => o.liveAt(now)).toList();
    final livePartner = partner.where((o) => o.liveAt(now)).toList();
    final more = extra;
    final total = liveMine.length + livePartner.length + (more?.count ?? 0);
    final waiting = loading || (more?.loading ?? false);
    final failed = more?.failed ?? false;
    const padding = EdgeInsets.symmetric(horizontal: ZadSpacing.gutter);
    return ZadWorldScaffold(
      world: ZadWorld.offers,
      eyebrow: liveMine.isEmpty ? null : l.offersEyebrowMine(liveMine.length),
      title: l.worldLabelOffers,
      stateLine: total == 0 ? l.offersStateEmpty : l.offersStateCount(total),
      scene: (loop) => OffersWorldScene(loop, live: total > 0),
      zado: const ZadWorldZado(left: 30, top: 50),
      showBack: showBack,
      onRefresh: onRefresh,
      slivers: <Widget>[
        SliverPadding(
          padding: padding.copyWith(top: ZadSpacing.md),
          sliver: SliverList.list(
            children: <Widget>[
              if (waiting && total == 0)
                ZadArtLoading(art: ZadArt.icon(ZadIconArt.gift, size: 64))
              else if (failed)
                ZadEmptyState(
                  icon: Icons.wifi_off,
                  art: ZadArt.icon(ZadIconArt.gift, size: 64),
                  title: l.dealsFailedTitle,
                  message: l.dealsFailedBody,
                  tone: ZadEmptyTone.problem,
                )
              else if (total == 0)
                ZadEmptyState(
                  icon: ZadIcons.prices,
                  art: ZadArt.icon(ZadIconArt.gift, size: 64),
                  title: l.offersEmptyTitle,
                  message: l.offersEmptyMessage,
                ),
              if (liveMine.isNotEmpty) ..._section(l.offersMineTitle, liveMine),
              if (livePartner.isNotEmpty)
                ..._section(l.offersPartnerTitle, livePartner),
            ],
          ),
        ),
        // Their own list, so an ad keeps its place when an offer above moves.
        if (more != null)
          SliverPadding(
            padding: padding,
            sliver: SliverList.list(children: more.cards),
          ),
      ],
    );
  }

  List<Widget> _section(String title, List<Offer> offers) => <Widget>[
    Padding(
      padding: const EdgeInsets.only(top: ZadSpacing.md, bottom: ZadSpacing.sm),
      child: Text(title, style: ZadType.titleSmall),
    ),
    ZadWorldCard(
      child: Column(
        children: <Widget>[
          for (final (i, o) in offers.indexed) ...<Widget>[
            if (i > 0) const ZadWorldDivider(),
            _OfferRow(offer: o, now: now, onOpenLink: onOpenLink),
          ],
        ],
      ),
    ),
  ];
}

const List<Color> _tints = <Color>[
  Color(0xFFE5473C),
  Color(0xFFF5B93A),
  Color(0xFF0F9B76),
  Color(0xFF3B82F6),
  ZadWorldColors.offers,
];

class _OfferRow extends StatelessWidget {
  const new({required this.offer, required this.now, required this.onOpenLink});

  final Offer offer;
  final DateTime now;
  final void Function(String url) onOpenLink;

  String _title(ZadL10n l, String Function(String?) currencyText) {
    if (offer.title.isNotEmpty) return offer.title;
    final fmt = NumberFormat('#,##0.##');
    if (offer.percent case final p? when p > 0) {
      return l.offersPercentOff(fmt.format(p));
    }
    if (offer.amount case final a? when a > 0) {
      return l.offersAmountOff(fmt.format(a), currencyText(offer.currency));
    }
    return l.offersFallbackTitle;
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final days = offer.daysLeft(now);
    final expiry = switch (days) {
      null => null,
      0 => l.offersExpiresToday,
      final d => l.offersExpiresInDays(d),
    };
    final tint = _tints[offer.store.hashCode.abs() % _tints.length];
    final link = offer.link;
    return ZadWorldRow(
      leading: ZadWorldTile(
        color: tint,
        child: ZadArt.icon(ZadIconArt.store, size: 30),
      ),
      title: offer.store,
      subtitle: expiry == null
          ? _title(l, context.currencyText)
          : '${_title(l, context.currencyText)} — $expiry',
      stateColor: days != null && days <= 1
          ? ZadColors.terracottaRust
          : ZadColors.inkMuted,
      onTap: link == null ? null : () => onOpenLink(link),
      trailing: _CodeButton(code: offer.code),
    );
  }
}

class _CodeButton extends StatelessWidget {
  const new({required this.code});

  final String? code;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final c = code;
    if (c == null) {
      return Text(
        l.offersNoCode,
        style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
      );
    }
    return Semantics(
      button: true,
      label: '${l.offersCopy} $c',
      excludeSemantics: true,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(44, 44),
          padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.md),
        ),
        onPressed: () {
          unawaited(Clipboard.setData(ClipboardData(text: c)));
          unawaited(HapticFeedback.selectionClick());
          ScaffoldMessenger.maybeOf(context)
              ?.showSnackBar(SnackBar(content: Text(l.offersCopied(c))));
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              c,
              style: ZadType.labelSmall,
              textDirection: TextDirection.ltr,
            ),
            Text(l.offersCopy, style: ZadType.labelSmall),
          ],
        ),
      ),
    );
  }
}
