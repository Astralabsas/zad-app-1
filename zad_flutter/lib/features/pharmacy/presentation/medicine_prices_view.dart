/// The price block of a medicine: the customer's own last purchase, the
/// neighbours' price (only when the server sent one above its floor) and the
/// prices a search found, each with its source and date. Nothing is estimated
/// here; no data says «مفيش سعر متاح».
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:url_launcher/url_launcher.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/core/money/money.dart';
import 'package:zad/shared/affiliate/data/affiliate_repository.dart';
import 'package:zad/shared/affiliate/domain/affiliate.dart';
import 'package:zad/shared/market/domain/market.dart';
import 'package:zad/shared/pharmacy/data/medicine_scan_remote.dart';

/// A price as text: no decimals for a whole number.
String moneyText(double v, [String currency = '']) {
  final decimals = v % 1 == 0
      ? 0
      : currency.isEmpty
      ? 2
      : moneyDecimals(currency);
  return '${v.toStringAsFixed(decimals)} $currency'.trim();
}

/// The block.
class MedicinePricesView extends ConsumerWidget {
  /// Creates it.
  const new({required this.prices, super.key});

  /// What is known.
  final MedicinePrices prices;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final muted = ZadType.labelSmall.copyWith(color: ZadColors.inkMuted);
    String day(DateTime d) => DateFormat.yMMMd(context.dateLocale).format(d);
    String shownCode(String code) =>
        currencyLabel(code, arabic: l.localeName.startsWith('ar'));
    final own = prices.own;
    final crowd = prices.crowd;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (prices.isEmpty)
          Text(
            l.msNoPrice,
            key: const ValueKey<String>('medicineNoPrice'),
            style: ZadType.bodyMedium,
          ),
        if (own != null)
          Text(
            l.msYourLast(moneyText(own.price), day(own.date)),
            style: ZadType.bodyMedium,
          ),
        if (crowd != null) ...<Widget>[
          const SizedBox(height: ZadSpacing.sm),
          Text(l.msCrowdLabel, style: ZadType.labelMedium),
          Text(
            l.msCrowdLine(
              moneyText(crowd.median, shownCode(crowd.currency)),
              crowd.count,
              day(crowd.lastDate),
            ),
            style: ZadType.bodyMedium,
          ),
        ],
        for (final w in prices.web) ...<Widget>[
          const SizedBox(height: ZadSpacing.sm),
          Text(
            '${w.official ? l.msLabelOfficial : l.msLabelStore}: '
            '${moneyText(w.price, shownCode(w.currency))}',
            style: ZadType.bodyMedium,
          ),
          Text(l.msSourceLine(w.store, day(w.fetchedAt)), style: muted),
          TextButton(
            onPressed: () => unawaited(_open(ref, w.sourceUrl)),
            child: Text(l.msOpenSource),
          ),
        ],
      ],
    );
  }
}

/// Amazon through the commission gate; anything else was already filtered by
/// the server's `commissionUrl` (https only, no unapproved SHEIN).
Future<void> _open(WidgetRef ref, String url) async {
  if (isAmazonUrl(url)) {
    await openAmazonLink(url, ref: ref, sourceScreen: 'medicine');
    return;
  }
  final uri = Uri.tryParse(url);
  if (uri == null || uri.scheme != 'https') return;
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } on Object catch (e) {
    debugPrint('[medicine] could not open: $e');
  }
}
