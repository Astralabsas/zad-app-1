/// Transparent subscription management, cancellation, and refund guide.
///
/// Explains Google Play auto-renewal cancellation without penalty, the 48-hour
/// and standard Play Store refund path, and provides direct links to Google
/// Play Subscriptions and Zad Support.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/navigation/zad_screens.dart';

const String _playSubscriptionsUrl =
    'https://play.google.com/store/account/subscriptions';

Future<bool> _openExternal(Uri uri) =>
    launchUrl(uri, mode: LaunchMode.externalApplication);

/// Localized label for the paywall's subscription-management trigger.
String paywallCancelButtonLabel(BuildContext context) =>
    _copyFor(context).triggerLabel;

/// Opens the subscription cancellation and refund guide bottom sheet.
Future<void> showPaywallCancelSheet(
  BuildContext context, {
  Future<bool> Function(Uri)? openUrl,
  VoidCallback? onOpenSupport,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  backgroundColor: ZadColors.surface,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(ZadRadii.sheet)),
  ),
  constraints: BoxConstraints(
    maxHeight: MediaQuery.sizeOf(context).height * 0.88,
  ),
  builder: (_) => _PaywallCancelSheet(
    openUrl: openUrl ?? _openExternal,
    onOpenSupport: onOpenSupport,
  ),
);

String _languageCode(BuildContext context) {
  final l10nLocale = Localizations.of<ZadL10n>(context, ZadL10n)?.localeName;
  if (l10nLocale != null) {
    return l10nLocale.split('_').first;
  }
  if (Directionality.of(context) == TextDirection.rtl) {
    return 'ar';
  }
  return Localizations.localeOf(context).languageCode;
}

_CancelCopy _copyFor(BuildContext context) => switch (_languageCode(context)) {
  'en' => _enCopy,
  'tr' => _trCopy,
  _ => _arCopy,
};

class _CancelCopy {
  const new({
    required this.triggerLabel,
    required this.title,
    required this.subtitle,
    required this.cancelLead,
    required this.cancelBody,
    required this.refundLead,
    required this.refundBody,
    required this.supportLead,
    required this.supportBody,
    required this.playButton,
    required this.supportButton,
  });

  final String triggerLabel;
  final String title;
  final String subtitle;
  final String cancelLead;
  final String cancelBody;
  final String refundLead;
  final String refundBody;
  final String supportLead;
  final String supportBody;
  final String playButton;
  final String supportButton;
}

// l10n: data-begin
const _CancelCopy _arCopy = _CancelCopy(
  triggerLabel: 'إدارة الاشتراك والإلغاء والاسترداد',
  title: 'إدارة الاشتراك والإلغاء',
  subtitle:
      'شفافية كاملة: أنت المتحكم في اشتراكك في أي وقت عبر Google Play.',
  cancelLead: 'إلغاء التجديد التلقائي في أي وقت',
  cancelBody:
      'تقدر تلغي التجديد التلقائي قبل موعد التجديد التالي بدون أي رسوم أو '
      'غرامات، وتستمر مزايا باقتك لحد آخر يوم في الفترة المدفوعة.',
  refundLead: 'سياسة الاسترداد عبر Google Play',
  refundBody:
      'لو اشتركت بالخطأ أو واجهت مشكلة، تقدر تطلب استرداد المبلغ خلال '
      '٤٨ ساعة من Google Play، أو حسب سياسة الاسترداد الرسمية للمتجر.',
  supportLead: 'مساعدة فورية من فريق زاد',
  supportBody:
      'لو احتجت متابعة لحالة الدفع أو تفعيل الباقة بعد الشراء، فريق '
      'الدعم هيساعدك بضغطة واحدة.',
  playButton: 'فتح اشتراكات Google Play',
  supportButton: 'التواصل مع الدعم للمساعدة',
);
// l10n: data-end

const _CancelCopy _enCopy = _CancelCopy(
  triggerLabel: 'Manage subscription, cancel & refund',
  title: 'Manage subscription & cancellation',
  subtitle:
      'Full transparency: you stay in control of your Google Play plan.',
  cancelLead: 'Cancel auto-renewal anytime',
  cancelBody:
      'Turn off auto-renewal anytime before your next billing date in Google '
      'Play with no penalty. Your benefits stay active until the period ends.',
  refundLead: 'Google Play 48-hour & standard refunds',
  refundBody:
      'If you subscribed by mistake or hit an issue, request a refund within '
      '48 hours via Google Play or through Play Store standard refund policy.',
  supportLead: '1-tap Support assistance',
  supportBody:
      'Need help checking payment status or plan activation after purchase? '
      'Our support team can assist right away.',
  playButton: 'Open Google Play Subscriptions',
  supportButton: 'Contact Support for help',
);

const _CancelCopy _trCopy = _CancelCopy(
  triggerLabel: 'Aboneliği yönet, iptal ve iade',
  title: 'Abonelik yönetimi ve iptal',
  subtitle:
      'Tam şeffaflık: Google Play aboneliğinizi dilediğiniz zaman yönetin.',
  cancelLead: 'Otomatik yenilemeyi istediğiniz zaman iptal edin',
  cancelBody:
      'Bir sonraki yenileme tarihinden önce Google Play üzerinden cezasız '
      'iptal edebilirsiniz. Mevcut dönem sonuna kadar haklarınız sürer.',
  refundLead: 'Google Play 48 saat ve standart iade yolu',
  refundBody:
      'Yanlışlıkla abone olduysanız veya sorun yaşadıysanız 48 saat içinde '
      'Google Play üzerinden veya standart Play iade politikasıyla '
      'iade isteyin.',
  supportLead: 'Tek dokunuşla Zad Destek',
  supportBody:
      'Ödeme durumu veya paket aktivasyonu konusunda yardıma ihtiyacınız '
      'varsa destek ekibimize hemen ulaşabilirsiniz.',
  playButton: 'Google Play Aboneliklerini Aç',
  supportButton: 'Destek ile İletişime Geç',
);

class _PaywallCancelSheet extends StatelessWidget {
  const new({required this.openUrl, required this.onOpenSupport});

  final Future<bool> Function(Uri) openUrl;
  final VoidCallback? onOpenSupport;

  Future<void> _openSubscriptions(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    var opened = false;
    try {
      opened = await openUrl(Uri.parse(_playSubscriptionsUrl));
    } on Object {
      opened = false;
    }
    if (opened) return;
    messenger.showSnackBar(
      const SnackBar(content: SelectableText(_playSubscriptionsUrl)),
    );
  }

  void _handleSupport(BuildContext context) {
    final custom = onOpenSupport;
    if (custom != null) {
      custom();
      return;
    }
    unawaited(ZadScreens.showHelpSupportScreen(context));
  }

  @override
  Widget build(BuildContext context) {
    final copy = _copyFor(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ZadSpacing.lg,
        0,
        ZadSpacing.lg,
        ZadSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: ZadColors.forestEmerald.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(ZadRadii.chip),
                ),
                child: Icon(
                  Icons.verified_user_outlined,
                  color: ZadColors.forestEmerald,
                  size: 22,
                ),
              ),
              const SizedBox(width: ZadSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      copy.title,
                      style: ZadType.titleMedium.copyWith(
                        color: ZadColors.ink,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: ZadSpacing.xs),
                    Text(
                      copy.subtitle,
                      style: ZadType.bodySmall.copyWith(
                        color: ZadColors.inkMuted,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                icon: Icon(Icons.close, color: ZadColors.inkMuted),
              ),
            ],
          ),
          const SizedBox(height: ZadSpacing.md),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  _InfoPointCard(
                    icon: Icons.event_available_outlined,
                    accent: ZadColors.forestEmerald,
                    lead: copy.cancelLead,
                    body: copy.cancelBody,
                  ),
                  const SizedBox(height: ZadSpacing.sm),
                  _InfoPointCard(
                    icon: Icons.currency_exchange_outlined,
                    accent: ZadColors.mustardOchre,
                    lead: copy.refundLead,
                    body: copy.refundBody,
                  ),
                  const SizedBox(height: ZadSpacing.sm),
                  _InfoPointCard(
                    icon: Icons.support_agent_outlined,
                    accent: ZadColors.info,
                    lead: copy.supportLead,
                    body: copy.supportBody,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: ZadSpacing.md),
          SizedBox(
            height: 50,
            child: FilledButton(
              key: const ValueKey<String>('paywall-cancel-open-play'),
              style: FilledButton.styleFrom(
                backgroundColor: ZadColors.forestEmerald,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(ZadRadii.card),
                ),
              ),
              onPressed: () => unawaited(_openSubscriptions(context)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Icon(Icons.open_in_new, size: 18),
                  const SizedBox(width: ZadSpacing.sm),
                  Flexible(
                    child: Text(
                      copy.playButton,
                      textAlign: TextAlign.center,
                      style: ZadType.labelLarge.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: ZadSpacing.sm),
          SizedBox(
            height: 48,
            child: OutlinedButton(
              key: const ValueKey<String>('paywall-cancel-open-support'),
              style: OutlinedButton.styleFrom(
                foregroundColor: ZadColors.forestEmerald,
                side: BorderSide(color: ZadColors.outline),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(ZadRadii.card),
                ),
              ),
              onPressed: () => _handleSupport(context),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Icon(Icons.support_agent, size: 18),
                  const SizedBox(width: ZadSpacing.sm),
                  Flexible(
                    child: Text(
                      copy.supportButton,
                      textAlign: TextAlign.center,
                      style: ZadType.labelLarge.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoPointCard extends StatelessWidget {
  const new({
    required this.icon,
    required this.accent,
    required this.lead,
    required this.body,
  });

  final IconData icon;
  final Color accent;
  final String lead;
  final String body;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(ZadSpacing.md),
    decoration: BoxDecoration(
      color: ZadColors.surfaceLow,
      borderRadius: BorderRadius.circular(ZadRadii.card),
      border: Border.all(color: ZadColors.outline),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.13),
            borderRadius: BorderRadius.circular(ZadRadii.chip),
          ),
          child: Icon(icon, size: 18, color: accent),
        ),
        const SizedBox(width: ZadSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                lead,
                style: ZadType.titleSmall.copyWith(
                  color: ZadColors.ink,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: ZadSpacing.xs),
              Text(
                body,
                style: ZadType.bodySmall.copyWith(
                  color: ZadColors.inkMuted,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
