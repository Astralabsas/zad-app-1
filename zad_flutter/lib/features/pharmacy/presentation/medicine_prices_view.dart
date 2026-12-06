/// The price block of a medicine: the customer's own last purchase, the
/// neighbours' price (only when the server sent one above its floor) and the
/// prices a search found, each with its source and date. Nothing is estimated
/// here; no data says «مفيش سعر متاح».
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:url_launcher/url_launcher.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/pharmacy/data/medicine_scan_remote.dart';

/// A price as text: no decimals for a whole number.
String moneyText(double v, [String currency = '']) =>
    '${v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(2)} $currency'
        .trim();

/// The block.
class MedicinePricesView extends StatelessWidget {
  /// Creates it.
  const new({required this.prices, super.key});

  /// What is known.
  final MedicinePrices prices;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final muted = ZadType.labelSmall.copyWith(color: ZadColors.inkMuted);
    String day(DateTime d) => DateFormat.yMMMd(context.dateLocale).format(d);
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
              moneyText(crowd.median, crowd.currency),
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
            '${moneyText(w.price, w.currency)}',
            style: ZadType.bodyMedium,
          ),
          Text(l.msSourceLine(w.store, day(w.fetchedAt)), style: muted),
          TextButton(
            onPressed: () => unawaited(
              launchUrl(
                Uri.parse(w.sourceUrl),
                mode: LaunchMode.externalApplication,
              ).catchError((Object _) => false),
            ),
            child: Text(l.msOpenSource),
          ),
        ],
      ],
    );
  }
}
