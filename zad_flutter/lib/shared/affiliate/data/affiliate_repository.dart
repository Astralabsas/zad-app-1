/// The catalogue and its clicks (`affiliate_products`, `affiliate_clicks`),
/// and opening a product the way Kotlin's `AffiliateHelper.open` does.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/affiliate/data/amazon_app.dart';
import 'package:zad/shared/affiliate/domain/affiliate.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';

/// Whether the account's market has an Amazon store to send customers to.
final amazonStoreAvailableProvider = Provider<bool>(
  (ref) => hasAmazonStore(ref.watch(accountCountryProvider)),
);

/// Kotlin's `loadAffiliateProducts`: the table, else the built-in six.
final affiliateProductsProvider = FutureProvider<List<AffiliateProduct>>((
  ref,
) async {
  // No Amazon store delivers to this market: no products, no buy buttons.
  if (!hasAmazonStore(ref.read(accountCountryProvider))) {
    return const <AffiliateProduct>[];
  }
  try {
    final rows = await ref
        .read(supabaseClientProvider)
        .from('affiliate_products')
        .select();
    final products = <AffiliateProduct>[
      for (final r in rows) affiliateFromJson(r),
    ];
    return products.isEmpty ? kDefaultAffiliateProducts : products;
  } on Object catch (e) {
    debugPrint('affiliate_products read failed: $e');
    return kDefaultAffiliateProducts;
  }
});

final RegExp _rowId = RegExp(r'^[0-9a-fA-F-]{36}$');

/// Records the click, then opens the product. A browser tab rather than the
/// Amazon app, which would open its home page and lose the commission
/// cookie; any handler at all if no browser tab can.
Future<void> openAffiliateProduct(
  WidgetRef ref,
  AffiliateProduct product, {
  required String sourceScreen,
}) async {
  final client = ref.read(supabaseClientProvider);
  try {
    await client.from('affiliate_clicks').insert(<String, dynamic>{
      // The built-in six have no row: their click is kept without one.
      'product_id': _rowId.hasMatch(product.id) ? product.id : null,
      'user_id': client.auth.currentUser?.id,
      'source_screen': sourceScreen,
    });
  } on Object catch (e) {
    debugPrint('affiliate click not recorded: $e');
  }
  final uri = Uri.parse(
    affiliateUrl(product, ref.read(accountCountryProvider)),
  );
  // The Amazon app first (owner, 2026-11-10); the browser tab without it.
  if (await openInAmazonApp(uri.toString())) return;
  try {
    if (await launchUrl(uri, mode: LaunchMode.inAppBrowserView)) return;
  } on Object catch (e) {
    debugPrint('affiliate browser tab failed: $e');
  }
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}

/// Opens a tagged Amazon [uri]: the Amazon app first (owner, 2026-11-10), a
/// browser tab without it, any handler at all as the last resort.
typedef AmazonOpener = Future<void> Function(Uri uri);

/// The Amazon app, a browser tab, any handler: [AmazonOpener]'s real one.
Future<void> openAmazonUri(Uri uri) async {
  if (await openInAmazonApp(uri.toString())) return;
  try {
    if (await launchUrl(uri, mode: LaunchMode.inAppBrowserView)) return;
  } on Object catch (e) {
    debugPrint('amazon tab failed: $e');
  }
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } on Object catch (e) {
    debugPrint('amazon browser failed: $e');
  }
}

/// How Amazon links open; a test overrides it to see the URL instead.
final amazonOpenerProvider = Provider<AmazonOpener>((ref) => openAmazonUri);

/// Records a click that has no catalogue product behind it (a search or a
/// built link), by the screen it came from.
typedef AmazonClickLogger = Future<void> Function(String sourceScreen);

/// `affiliate_clicks` row with `product_id` null (the column is nullable
/// since 20261115150000); a test overrides it to record the screen.
final amazonClickLoggerProvider = Provider<AmazonClickLogger>((ref) {
  return (sourceScreen) =>
      _insertClick(ref.read(supabaseClientProvider), sourceScreen);
});

Future<void> _insertClick(SupabaseClient client, String sourceScreen) async {
  await client.from('affiliate_clicks').insert(<String, dynamic>{
    'user_id': client.auth.currentUser?.id,
    'source_screen': sourceScreen,
  });
}

/// The same row where there is no `ref`: a tapped notification.
Future<void> recordShopClick(String sourceScreen) =>
    _insertClick(Supabase.instance.client, sourceScreen);

/// Records a shop click (Amazon or SHEIN) by the screen it came from. Fire
/// and forget: never delays the open, never throws.
void logShopClick(WidgetRef ref, String sourceScreen) {
  try {
    unawaited(
      ref.read(amazonClickLoggerProvider)(sourceScreen).catchError((Object e) {
        debugPrint('shop click not recorded: $e');
      }),
    );
  } on Object catch (e) {
    debugPrint('shop click not recorded: $e');
  }
}

/// Opens a link Zad did not build here (a deal, a «حاجة خلصت» button, a
/// recipe's source) through [commissionUrl]: an Amazon link earns or becomes a
/// tagged search for [term], a SHEIN link does not open. The Amazon app first,
/// a browser tab without it. An Amazon click is recorded under [sourceScreen];
/// null when the caller recorded it already.
Future<void> openAmazonLink(
  String url, {
  required WidgetRef ref,
  required String? sourceScreen,
  String? term,
}) async {
  final safe = commissionUrl(url, ref.read(accountCountryProvider), term: term);
  if (safe == null) return;
  if (sourceScreen != null && isAmazonUrl(safe)) {
    logShopClick(ref, sourceScreen);
  }
  await ref.read(amazonOpenerProvider)(Uri.parse(safe));
}

/// Kotlin's `AffiliateHelper.open` over `productUrl(asin = null, …)`:
/// a tagged search for [term] in the account's own store, in a browser tab
/// when the Amazon app is not there. The click is recorded under
/// [sourceScreen].
Future<void> openAmazonSearch(
  WidgetRef ref,
  String term, {
  required String sourceScreen,
}) async {
  final country = ref.read(accountCountryProvider);
  if (!hasAmazonStore(country)) return;
  final uri = Uri.parse(amazonSuggestUrl(term, country));
  logShopClick(ref, sourceScreen);
  await ref.read(amazonOpenerProvider)(uri);
}
