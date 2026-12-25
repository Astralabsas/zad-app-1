/// «تسوق من SHEIN» on Home: its own bar of the server's picks (trending and
/// what the home needs).
///
/// No business logic here: `zad_shein_picks(p_limit)` orders the picks and
/// chooses the country and the link; this shows them, the ones with a photo
/// first, and a drawing where there is none. Fail-soft like world_views.dart:
/// a failed, empty or `ok: false` answer renders nothing at all.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zad/core/data/edge_client.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_network_image.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/affiliate/data/affiliate_repository.dart';
import 'package:zad/shared/affiliate/data/shein_app.dart';
import 'package:zad/shared/affiliate/domain/affiliate.dart';
import 'package:zad/shared/market/domain/market.dart';
import 'package:zad/shared/modes/application/modes_controller.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';

/// How many picks the strip asks the server for.
const int kSheinPicksAsked = 10;

/// Where a click from the bar is recorded.
const String kSheinBarSource = 'shein_home_bar';

/// A stand-in photo from Unsplash (not SHEIN's own picture of the item).
bool isUnsplashPhoto(String url) =>
    Uri.tryParse(url)?.host.endsWith('unsplash.com') ?? false;

/// A stand-in photo from Pexels, credited the same way.
bool isPexelsPhoto(String url) =>
    Uri.tryParse(url)?.host == 'images.pexels.com';

/// One pick, as `zad_shein_picks` returns it.
class SheinPick {
  /// Creates a pick.
  const new({
    required this.id,
    required this.title,
    required this.imageUrl,
    required this.price,
    required this.currency,
    required this.reason,
    required this.webUrl,
    required this.appUrl,
    this.section = false,
  });

  /// The server's id for it.
  final String id;

  /// Its name.
  final String title;

  /// Its picture, if any.
  final String imageUrl;

  /// The price as the server formatted it.
  final String price;

  /// The currency code.
  final String currency;

  /// `trending` or `needed`.
  final String reason;

  /// Its page on the web.
  final String webUrl;

  /// SHEIN app deep link.
  final String appUrl;

  /// Its link is the store, not this product: no price, no reason.
  final bool section;

  /// A pick, or null when the row has nothing to show, or no link that earns
  /// ([sheinPickLink]).
  static SheinPick? fromJson(Object? raw) {
    if (raw is! Map) return null;
    String s(String k) => raw[k] == null ? '' : '${raw[k]}'.trim();
    final title = s('title');
    final web = sheinPickLink(s('web_url')) ?? '';
    final app = sheinPickLink(s('app_url')) ?? '';
    if (title.isEmpty || (web.isEmpty && app.isEmpty)) return null;
    return SheinPick(
      id: s('id'),
      title: title,
      imageUrl: s('image_url'),
      price: s('price'),
      currency: s('currency'),
      reason: s('reason'),
      webUrl: web,
      appUrl: app,
      section: raw['section'] == true,
    );
  }
}

/// Asks `zad-brain` for this customer's picks (`shein_picks`); with [refresh]
/// it first looks for new ones. Null on any failure.
typedef SheinPicksCall = Future<Object?> Function({required bool refresh});

/// The real call. A test replaces it.
final Provider<SheinPicksCall> sheinPicksCallProvider =
    Provider<SheinPicksCall>((ref) {
      return ({required bool refresh}) async {
        try {
          final response = await invokeEdge(
            ref.read(supabaseClientProvider),
            'zad-brain',
            body: <String, dynamic>{
              'action': 'shein_picks',
              'refresh': refresh,
            },
          );
          return response.data;
        } on Object catch (e) {
          debugPrint('shein_picks failed: $e');
          return null;
        }
      };
    });

/// One search for new picks per app run.
class _RefreshedThisRun {
  bool done = false;
}

final Provider<_RefreshedThisRun> _refreshedThisRun =
    Provider<_RefreshedThisRun>((ref) => _RefreshedThisRun());

List<SheinPick> _picksFrom(Object? raw) {
  if (raw is! Map || raw['ok'] != true) return const <SheinPick>[];
  final items = raw['items'];
  if (items is! List) return const <SheinPick>[];
  final picks = <SheinPick>[for (final i in items) ?SheinPick.fromJson(i)];
  // The ones with a photo lead, each group in the server's order; the rest
  // are drawn from the art kit, never dropped (owner, 2026-12-01).
  return <SheinPick>[
    ...picks.where((p) => p.imageUrl.isNotEmpty),
    ...picks.where((p) => p.imageUrl.isEmpty),
  ];
}

/// The picks; empty on any failure, an empty list or `ok: false`.
///
/// The server reads them for this customer (`zad-brain`, `shein_picks`): what
/// the home needs, what was searched, the season, then the trending ones, each
/// opening the best-matching dashboard offer. When that answer is missing the
/// RPC gives the same list without the personal part. A list older than a day
/// asks the server to look again, once per app run, and shows what it found.
final FutureProvider<List<SheinPick>> sheinPicksProvider =
    FutureProvider.autoDispose<List<SheinPick>>((ref) async {
      final call = ref.watch(sheinPicksCallProvider);
      final answer = await call(refresh: false);
      if (!ref.mounted) return const <SheinPick>[];
      if (answer is Map && answer['ok'] == true) {
        final once = ref.read(_refreshedThisRun);
        if (answer['due'] == true && !once.done) {
          once.done = true;
          unawaited(() async {
            final fresh = await call(refresh: true);
            if (fresh is Map && fresh['refreshed'] == true && ref.mounted) {
              ref.invalidateSelf();
            }
          }());
        }
        return _picksFrom(answer);
      }
      final raw = await ref
          .watch(worldViewsRepositoryProvider)
          .fetch(
            'zad_shein_picks',
            params: <String, dynamic>{'p_limit': kSheinPicksAsked},
          );
      return _picksFrom(raw);
    });

/// Opens a pick: the SHEIN app first, its web page when the app is not there.
typedef SheinOpener = Future<void> Function(SheinPick pick);

/// Launches one URL; false when nothing could open it.
typedef SheinLauncher = Future<bool> Function(Uri uri, LaunchMode mode);

Future<bool> _try(String url, LaunchMode mode, SheinLauncher launch) async {
  final uri = Uri.tryParse(url);
  if (uri == null || url.isEmpty) return false;
  try {
    return await launch(uri, mode);
  } on Object catch (e) {
    debugPrint('shein open failed: $e');
    return false;
  }
}

/// The SHEIN app first; then the app link, and the web link when nothing
/// takes it.
Future<void> openSheinPick(
  SheinPick pick, {
  SheinLauncher launch = _launch,
  Future<bool> Function(String url) openApp = openInSheinApp,
}) async {
  if (await openApp(pick.appUrl)) return;
  if (await _try(pick.appUrl, LaunchMode.externalApplication, launch)) {
    return;
  }
  await _try(pick.webUrl, LaunchMode.externalApplication, launch);
}

Future<bool> _launch(Uri uri, LaunchMode mode) => launchUrl(uri, mode: mode);

/// How picks open; a test overrides it to see which URL was asked for.
final sheinOpenerProvider = Provider<SheinOpener>((ref) => openSheinPick);

/// The bar. Nothing when there are no picks, or in وضع الطوارئ.
class HomeSheinStrip extends ConsumerWidget {
  /// Creates the bar.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // وضع الطوارئ: no buying suggestions at all.
    if (ref.watch(modesControllerProvider.select((v) => v.broke != null))) {
      return const SizedBox.shrink();
    }
    final picks = ref.watch(sheinPicksProvider).value ?? const <SheinPick>[];
    if (picks.isEmpty) return const SizedBox.shrink();
    final open = ref.watch(sheinOpenerProvider);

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
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        ZadArt.icon(ZadIconArt.cart, size: 22),
                        const SizedBox(width: ZadSpacing.sm),
                        Expanded(
                          child: Text(
                            context.l10n.sheinBarTitle,
                            style: ZadType.titleMedium.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: ZadSpacing.xs),
                    Text(
                      context.l10n.sheinBarSub,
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
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      for (var i = 0; i < picks.length; i++) ...<Widget>[
                        if (i > 0) const SizedBox(width: ZadSpacing.sm),
                        _PickCard(
                          pick: picks[i],
                          onOpen: () {
                            logShopClick(ref, kSheinBarSource);
                            unawaited(open(picks[i]));
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: ZadSpacing.md),
              // The one disclosure line the owner approved (item 49).
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.lg),
                child: Text(
                  context.l10n.amazonDisclosure,
                  style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
                ),
              ),
              // A stock photo stands in when SHEIN's page gives none; its terms
              // ask for a visible credit, and it tells the customer the photo
              // shows the kind of item, not the exact one.
              if (picks.any((p) => isUnsplashPhoto(p.imageUrl)))
                _StandInCredit(
                  url: 'https://unsplash.com',
                  text: context.l10n.sheinUnsplashCredit,
                ),
              if (picks.any((p) => isPexelsPhoto(p.imageUrl)))
                _StandInCredit(
                  url: 'https://www.pexels.com',
                  text: context.l10n.sheinPexelsCredit,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StandInCredit extends StatelessWidget {
  const new({required this.url, required this.text});

  final String url;
  final String text;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: TextButton(
      onPressed: () => unawaited(
        launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
      ),
      style: TextButton.styleFrom(
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.lg),
      ),
      child: Text(
        text,
        style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
      ),
    ),
  );
}

class _PickCard extends StatelessWidget {
  const new({required this.pick, required this.onOpen});

  final SheinPick pick;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final needed = pick.reason == 'needed';
    final reason = switch (pick.reason) {
      'needed' => context.l10n.sheinBarNeeded,
      'trending' => context.l10n.sheinBarTrending,
      'liked' => context.l10n.sheinBarLiked,
      _ => '',
    };
    final cur = currencyLabel(
      pick.currency,
      arabic: context.l10n.localeName.startsWith('ar'),
    );
    final price = '${pick.price} $cur'.trim();
    // No photo (or none that loads): the art-kit drawing on its own ground.
    final fallback = ColoredBox(
      key: const ValueKey<String>('shein-pick-art'),
      color: ZadColors.mint50,
      child: Center(child: ZadArt.icon(ZadIconArt.cart, size: 56)),
    );
    return SizedBox(
      width: 148,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: ZadColors.surfaceLow,
          borderRadius: BorderRadius.circular(ZadRadii.card),
        ),
        child: Padding(
          padding: const EdgeInsets.all(ZadSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(ZadRadii.chip),
                child: SizedBox(
                  width: 124,
                  height: 84,
                  child: pick.imageUrl.isEmpty
                      ? fallback
                      : ZadNetworkImage(
                          pick.imageUrl,
                          fallback: fallback,
                          fit: BoxFit.cover,
                          width: 124,
                          height: 84,
                        ),
                ),
              ),
              const SizedBox(height: ZadSpacing.sm),
              Text(
                pick.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: ZadType.bodyMedium.copyWith(fontWeight: FontWeight.w600),
              ),
              if (pick.section)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: ZadSpacing.sm,
                  ),
                  decoration: BoxDecoration(
                    color: ZadColors.mint50,
                    borderRadius: BorderRadius.circular(ZadRadii.chip),
                  ),
                  child: Text(
                    context.l10n.sheinBarSection,
                    style: ZadType.labelSmall,
                  ),
                ),
              if (!pick.section && price.isNotEmpty)
                Text(price, style: ZadType.labelSmall),
              if (!pick.section && reason.isNotEmpty)
                Text(
                  reason,
                  style: ZadType.labelSmall.copyWith(
                    color: needed
                        ? ZadColors.terracottaRust
                        : ZadColors.inkMuted,
                  ),
                ),
              const Spacer(),
              const SizedBox(height: ZadSpacing.sm),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonal(
                  onPressed: onOpen,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: ZadSpacing.sm,
                    ),
                  ),
                  child: pick.section
                      ? Text(
                          context.l10n.sheinBarOpenStore,
                          semanticsLabel: context.l10n.sheinBarOpenStoreLabel,
                        )
                      : Text(context.l10n.sheinBarOpen),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
