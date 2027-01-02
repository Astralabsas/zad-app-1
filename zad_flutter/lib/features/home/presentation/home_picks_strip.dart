/// «ترشيحات زاد» on Home: the social picks the Telegram bot also sends, with
/// their pictures (item 53).
///
/// One source: `zad_week_trends` reads `zad_social_picks` for the account's
/// country, in the server's order. The only picture drawn is a YouTube cover
/// built from the video id; anything else gets a drawing. Nothing for a child
/// account, in وضع الطوارئ, or when the read fails.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zad/core/design/components/zad_network_image.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/modes/application/modes_controller.dart';
import 'package:zad/shared/navigation/destinations.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';

/// How many picks the bar asks the server for.
const int kHomePicksAsked = 12;

// Posts and videos only: a shop link never opens from this bar.
final RegExp _social = RegExp(
  r'^https://(www\.)?(youtube\.com|youtu\.be|tiktok\.com|instagram\.com)/',
);

final RegExp _youtube = RegExp(
  r'^https://www\.youtube\.com/watch\?v=([\w-]{6,20})$',
);

/// One pick.
class HomePick {
  /// Creates a pick.
  const new({
    required this.url,
    required this.title,
    required this.summary,
    this.kind = '',
  });

  /// The post or video.
  final String url;

  /// Its title.
  final String title;

  /// The server's short line, possibly empty.
  final String summary;

  /// The server's kind (`recipe`, `offer`, ...), empty when missing.
  final String kind;

  /// The YouTube cover, or empty.
  String get imageUrl {
    final id = _youtube.firstMatch(url)?.group(1);
    return id == null ? '' : 'https://i.ytimg.com/vi/$id/hqdefault.jpg';
  }

  /// Reads one row; null without a social https link and a title.
  static HomePick? fromJson(Object? row) {
    if (row is! Map) return null;
    final url = row['source_url'];
    final title = row['title'];
    if (url is! String || !_social.hasMatch(url)) return null;
    if (title is! String || title.trim().isEmpty) return null;
    return HomePick(
      url: url,
      title: title.trim(),
      summary: '${row['summary'] ?? ''}'.trim(),
      kind: '${row['kind'] ?? ''}',
    );
  }
}

/// The picks; empty on any failure.
final FutureProvider<List<HomePick>> homePicksProvider =
    FutureProvider.autoDispose<List<HomePick>>((ref) async {
      final raw = await ref
          .watch(worldViewsRepositoryProvider)
          .fetch(
            'zad_week_trends',
            params: <String, dynamic>{'p_limit': kHomePicksAsked},
          );
      if (raw is! List) return const <HomePick>[];
      return <HomePick>[for (final r in raw) ?HomePick.fromJson(r)];
    });

/// Opens a pick; a test overrides it.
final homePickOpenerProvider = Provider<Future<void> Function(HomePick)>(
  (ref) => (pick) async {
    final uri = Uri.tryParse(pick.url);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Object catch (e) {
      debugPrint('pick open failed: $e');
    }
  },
);

/// The bar.
class HomePicksStrip extends ConsumerWidget {
  /// Creates the bar.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(isChildRoleProvider) ||
        ref.watch(modesControllerProvider.select((v) => v.broke != null))) {
      return const SizedBox.shrink();
    }
    final picks = ref.watch(homePicksProvider).value ?? const <HomePick>[];
    if (picks.isEmpty) return const SizedBox.shrink();
    final open = ref.watch(homePickOpenerProvider);
    return Padding(
      padding: const EdgeInsets.only(bottom: ZadSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            context.l10n.picksBarTitle,
            style: ZadType.titleMedium.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: ZadSpacing.sm),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (var i = 0; i < picks.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(width: ZadSpacing.sm),
                  _Card(
                    pick: picks[i],
                    onTap: () => unawaited(open(picks[i])),
                    onKitchen: () => unawaited(
                      ZadScreens.showHouseholdSection(
                        context,
                        HouseholdSection.pantry,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const new({required this.pick, required this.onTap, required this.onKitchen});

  final HomePick pick;
  final VoidCallback onTap;
  final VoidCallback onKitchen;

  @override
  Widget build(BuildContext context) {
    final fallback = ColoredBox(
      color: ZadColors.mint50,
      child: Center(child: ZadArt.icon(ZadIconArt.cart, size: 48)),
    );
    return SizedBox(
      width: 180,
      child: Material(
        color: ZadColors.surfaceLow,
        borderRadius: BorderRadius.circular(ZadRadii.card),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Stack(
                children: <Widget>[
                  SizedBox(
                    width: 180,
                    height: 101,
                    child: pick.imageUrl.isEmpty
                        ? fallback
                        : ZadNetworkImage(
                            pick.imageUrl,
                            fallback: fallback,
                            fit: BoxFit.cover,
                            width: 180,
                            height: 101,
                          ),
                  ),
                  if (pick.kind == 'recipe')
                    PositionedDirectional(
                      top: 0,
                      start: 0,
                      child: _KitchenBadge(onTap: onKitchen),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.all(ZadSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      pick.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: ZadType.bodyMedium.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (pick.summary.isNotEmpty)
                      Text(
                        pick.summary,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: ZadType.labelSmall.copyWith(
                          color: ZadColors.inkMuted,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// «المطبخ» on a recipe's picture; its own tap, not the card's.
class _KitchenBadge extends StatelessWidget {
  const new({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = context.l10n.picksKitchenBadge;
    return Semantics(
      container: true,
      button: true,
      label: label,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(ZadRadii.pill),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: kZadMinTapTarget,
              minHeight: kZadMinTapTarget,
            ),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Container(
                margin: const EdgeInsets.all(ZadSpacing.sm),
                padding: const EdgeInsets.symmetric(
                  horizontal: ZadSpacing.sm,
                  vertical: ZadSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: ZadColors.surfaceLow,
                  borderRadius: BorderRadius.circular(ZadRadii.pill),
                ),
                child: ExcludeSemantics(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(Icons.restaurant_rounded, size: 14),
                      const SizedBox(width: ZadSpacing.xs),
                      Text(
                        label,
                        style: ZadType.labelSmall.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
