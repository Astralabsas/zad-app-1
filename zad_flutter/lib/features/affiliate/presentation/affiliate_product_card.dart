/// Kotlin's `AffiliateProductCard` + `BuyButton`: picture with the orange
/// «أمازون» tag, name, average price, «اشترِ من أمازون».
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:zad/core/design/components/zad_network_image.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/affiliate/domain/affiliate.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/market/domain/market.dart';

const Color _amazonOrange = Color(0xFFFF9900);

String _price(double v) => NumberFormat('#,##0.##', 'en').format(v);

/// One product.
class AffiliateProductCard extends ConsumerWidget {
  /// Creates the card.
  const new({
    required this.product,
    required this.onBuy,
    this.width,
    super.key,
  });

  /// The product.
  final AffiliateProduct product;

  /// Opens it.
  final VoidCallback onBuy;

  /// Fixed width inside a horizontal row.
  final double? width;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final riyal = currencyLabel(
      'SAR',
      arabic: context.l10n.localeName.startsWith('ar'),
    );
    final image = product.imageUrl;
    // The catalogue's price is Amazon.sa's, in riyals: shown to a Saudi
    // account only — an Egyptian one saw «45 ر.س» for a bottle of oil.
    final showPrice = showsCatalogPrice(
      product,
      ref.watch(accountCountryProvider),
    );
    return SizedBox(
      width: width,
      child: Material(
        color: ZadColors.surface,
        elevation: 1,
        shadowColor: ZadColors.shadowSpot,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onBuy,
          child: Padding(
            padding: const EdgeInsets.all(ZadSpacing.md),
            child: Row(
              children: <Widget>[
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: SizedBox.square(
                    dimension: 88,
                    child: Stack(
                      fit: StackFit.expand,
                      children: <Widget>[
                        ColoredBox(color: ZadColors.surfaceLow),
                        if (image != null && image.isNotEmpty)
                          ZadNetworkImage(
                            image,
                            fit: BoxFit.cover,
                            semanticLabel: product.nameAr,
                            fallback: Icon(
                              ZadIcons.shopping,
                              size: 28,
                              color: ZadColors.outline,
                            ),
                          )
                        else
                          Icon(
                            ZadIcons.shopping,
                            size: 28,
                            color: ZadColors.outline,
                          ),
                        PositionedDirectional(
                          top: 0,
                          start: 0,
                          child: DecoratedBox(
                            decoration: const BoxDecoration(
                              color: _amazonOrange,
                              borderRadius: BorderRadiusDirectional.only(
                                bottomEnd: Radius.circular(10),
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              child: Text(
                                context.l10n.affAmazon,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: ZadSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        product.nameAr,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: ZadType.titleSmall.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (showPrice) ...<Widget>[
                        const SizedBox(height: ZadSpacing.xs),
                        Text(
                          '${_price(product.averagePriceSar)} $riyal',
                          style: ZadType.bodyLarge.copyWith(
                            fontWeight: FontWeight.w700,
                            color: ZadColors.green700,
                          ),
                        ),
                      ],
                      const SizedBox(height: ZadSpacing.sm),
                      SizedBox(
                        height: 40,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: _amazonOrange,
                            padding: const EdgeInsets.symmetric(
                              horizontal: ZadSpacing.lg,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: onBuy,
                          icon: const Icon(ZadIcons.shopping, size: 16),
                          label: Text(
                            context.l10n.affBuyAmazon,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
