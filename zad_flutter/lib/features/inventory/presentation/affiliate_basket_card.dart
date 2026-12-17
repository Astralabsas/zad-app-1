/// 1-tap affiliate basket card and honest commission disclosure for the
/// shopping list (roadmap item 6.6).
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/worlds/world_card.dart';
import 'package:zad/shared/worlds/world_tone.dart';

typedef _AffiliateBasketCopy = ({
  String badge,
  String title,
  String disclosure,
  String cta,
  String learnMore,
  String detailsBody,
});

_AffiliateBasketCopy _copyFor(String languageCode, int itemCount) {
  // l10n: data-begin
  return switch (languageCode) {
    'tr' => (
      badge: 'Amazon ve SHEIN iş ortaklığı bağlantıları',
      title: 'Akıllı alışveriş sepetini hazırla',
      disclosure:
          'İş ortaklığı açıklaması: Zad, size ek maliyet olmadan komisyon '
          'kazanabilir.',
      cta: 'Akıllı sepeti hazırla ($itemCount)',
      learnMore: 'Detaylar',
      detailsBody:
          'Zad, alışveriş listenizdeki eksik ürünler için Amazon ve SHEIN '
          'üzerinden akıllı bir sepet oluşturmanıza yardımcı olur. Bu '
          'bağlantılar üzerinden yapılan alışverişlerden size hiçbir ek '
          'maliyet yansımadan komisyon kazanabiliriz.',
    ),
    'en' => (
      badge: 'Amazon & SHEIN affiliate links',
      title: 'Smart affiliate basket',
      disclosure:
          'Affiliate disclosure: Zad may earn a commission at no extra cost '
          'to you.',
      cta: 'Prepare smart basket ($itemCount)',
      learnMore: 'Learn more',
      detailsBody:
          'Zad can help assemble a shopping basket on Amazon and SHEIN for '
          'the missing items on your list. Purchases made through these '
          'links may earn Zad a commission at no extra cost to you.',
    ),
    _ => (
      badge: 'روابط أفلييت أمازون وشي إن',
      title: 'سلة التسوق الذكية',
      disclosure:
          'إفصاح الشراكة: قد يحصل زاد على عمولة دون أي تكلفة إضافية عليك.',
      cta: 'جهّز السلة الذكية ($itemCount)',
      learnMore: 'التفاصيل',
      detailsBody:
          'يساعدك زاد في تجهيز سلة تسوق ذكية عبر أمازون وشي إن للنواقص في '
          'قائمتك. قد يحصل زاد على عمولة من المشتريات عبر هذه الروابط دون '
          'أي زيادة في السعر عليك.',
    ),
  };
  // l10n: data-end
}

/// Shows an honest affiliate commission disclosure dialog for Amazon & SHEIN.
Future<void> showAffiliateBasketDisclosure(BuildContext context) {
  final code = Localizations.localeOf(context).languageCode;
  final copy = _copyFor(code, 0);
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(copy.badge),
      content: Text(copy.detailsBody),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text(dialogContext.l10n.commonClose),
        ),
      ],
    ),
  );
}

/// Displays the affiliate disclosure badge and a 1-tap action to assemble a
/// smart affiliate basket for [itemCount] missing shopping list items.
class AffiliateBasketCard extends StatelessWidget {
  /// Creates the affiliate basket card.
  const new({
    required this.itemCount,
    required this.onBuildBasket,
    this.onLearnMore,
    super.key,
  });

  /// Number of missing items to prepare in the smart basket.
  final int itemCount;

  /// Invoked when the customer taps the 1-tap smart basket button.
  final VoidCallback onBuildBasket;

  /// Optional callback to show additional affiliate disclosure details.
  final VoidCallback? onLearnMore;

  @override
  Widget build(BuildContext context) {
    final code = Localizations.localeOf(context).languageCode;
    final copy = _copyFor(code, itemCount);
    final tone = ZadWorldTone.of(context);
    return ZadWorldCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            spacing: ZadSpacing.sm,
            runSpacing: ZadSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: <Widget>[
              _DisclosureBadge(label: copy.badge),
              if (onLearnMore != null)
                TextButton(
                  key: const ValueKey<String>(
                    'shopping-affiliate-learn-more-btn',
                  ),
                  onPressed: onLearnMore,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, kZadMinTapTarget),
                    padding: const EdgeInsets.symmetric(
                      horizontal: ZadSpacing.sm,
                    ),
                  ),
                  child: Text(copy.learnMore),
                ),
            ],
          ),
          const SizedBox(height: ZadSpacing.sm),
          Text(
            copy.title,
            style: ZadType.titleSmall.copyWith(color: tone.ink),
          ),
          const SizedBox(height: ZadSpacing.xs),
          Text(
            copy.disclosure,
            style: ZadType.bodySmall.copyWith(color: tone.inkMuted),
          ),
          const SizedBox(height: ZadSpacing.md),
          FilledButton.icon(
            key: const ValueKey<String>('shopping-affiliate-basket-btn'),
            onPressed: onBuildBasket,
            icon: const Icon(ZadIcons.assistant, size: 18),
            label: Text(copy.cta),
            style: FilledButton.styleFrom(
              backgroundColor: ZadColors.green800,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(kZadMinTapTarget),
              shape: const StadiumBorder(),
            ),
          ),
        ],
      ),
    );
  }
}

class _DisclosureBadge extends StatelessWidget {
  const new({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: ZadSpacing.sm,
      vertical: ZadSpacing.xs,
    ),
    decoration: BoxDecoration(
      color: ZadColors.mint50,
      borderRadius: BorderRadius.circular(ZadRadii.pill),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const Icon(
          Icons.info_outline,
          size: 14,
          color: ZadColors.green700,
        ),
        const SizedBox(width: ZadSpacing.xs),
        Flexible(
          child: Text(
            label,
            style: ZadType.labelSmall.copyWith(
              color: ZadColors.green700,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}
