/// SHEIN picks for the merged shopping block (home_shop_block.dart): the
/// server's picks (trending and what the home needs).
///
/// No business logic here: `zad_shein_picks(p_limit)` orders the picks and
/// chooses the country; this only shows them. Fail-soft like world_views.dart:
/// a failed, empty or `ok: false` answer renders nothing at all.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zad/shared/affiliate/data/shein_app.dart';
import 'package:zad/shared/worlds/application/world_views.dart';

/// How many picks the strip asks the server for.
const int kSheinPicksAsked = 10;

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

  /// A pick, or null when the row has nothing to show or open.
  static SheinPick? fromJson(Object? raw) {
    if (raw is! Map) return null;
    String s(String k) => raw[k] == null ? '' : '${raw[k]}'.trim();
    final title = s('title');
    final web = s('web_url');
    final app = s('app_url');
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
    );
  }
}

/// The picks; empty on any failure, an empty list or `ok: false`.
final FutureProvider<List<SheinPick>> sheinPicksProvider =
    FutureProvider.autoDispose<List<SheinPick>>((ref) async {
      final raw = await ref
          .watch(worldViewsRepositoryProvider)
          .fetch(
            'zad_shein_picks',
            params: <String, dynamic>{'p_limit': kSheinPicksAsked},
          );
      if (raw is! Map || raw['ok'] != true) return const <SheinPick>[];
      final items = raw['items'];
      if (items is! List) return const <SheinPick>[];
      // A pick with no picture is a blue-basket placeholder card, so it is
      // not shown (owner, 2026-11-29): the seeded rows have no image.
      return <SheinPick>[
        for (final i in items)
          if (SheinPick.fromJson(i) case final p? when p.imageUrl.isNotEmpty) p,
      ];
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
