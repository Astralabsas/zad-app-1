/// One inline AdMob banner in its own room (owner 11/11: an ad with every
/// AI request and every receipt scan, and never over a task or a button).
///
/// A failed load is tried again ([AdRetry]), and a loaded ad is kept alive
/// when it scrolls out of a list.
///
/// It takes no room until an ad has loaded, sits under the content it follows
/// with a small «إعلان» label above it, and is never placed inside a card,
/// over a list item, or next to a button. Nothing loads unless
/// [adsAllowedProvider] allows ads, the build has an inline unit, and the
/// consent the SDK holds lets it ask for one.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/env/zad_env.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/ads/data/ad_retry.dart';
import 'package:zad/shared/ads/data/ad_revenue.dart';
import 'package:zad/shared/ads/data/ads_sdk.dart';

/// The unit in use: Google's adaptive-banner test unit outside release, the
/// configured one in release, or none.
String get inlineAdUnit => kReleaseMode
    ? ZadEnv.admobInlineUnit
    : 'ca-app-pub-3940256099942544/9214589741';

/// The tallest an inline banner may be, in dp. Without a cap
/// `getCurrentOrientationInlineAdaptiveBannerAdSize` lets the server pick any
/// height up to the screen's, so on a 360x640 phone the «banner» took ~40% of
/// the screen (QA emulator walk, 2026-12-07). 250 is the medium-rectangle
/// height: a real ad still fits, a room never swallows the page.
const int kInlineAdMaxHeight = 250;

/// The size to ask for in a column [width] dp wide.
AdSize inlineAdSizeFor(int width) =>
    AdSize.getInlineAdaptiveBannerAdSize(width, kInlineAdMaxHeight);

/// The height to reserve for an ad the platform says is [real] dp tall.
double inlineAdHeight(int real) => real.clamp(1, kInlineAdMaxHeight).toDouble();

/// The ad.
class ZadInlineAd extends ConsumerStatefulWidget {
  /// Creates it.
  const new({super.key});

  @override
  ConsumerState<ZadInlineAd> createState() => _ZadInlineAdState();
}

class _ZadInlineAdState extends ConsumerState<ZadInlineAd>
    with AutomaticKeepAliveClientMixin {
  BannerAd? _ad;
  AdSize? _size;
  bool _asked = false;
  final AdRetry _retry = AdRetry();

  @override
  bool get wantKeepAlive => _ad != null;

  void _retryLater(double width) {
    if (mounted) _retry.schedule(() => unawaited(_load(width)));
  }

  Future<void> _load(double width) async {
    _asked = true;
    if (inlineAdUnit.isEmpty || !ref.read(adsAllowedProvider)) return;
    if (!await AdsSdk.prepare(askConsent: false)) return;
    final size = inlineAdSizeFor(width.truncate());
    final ad = BannerAd(
      adUnitId: inlineAdUnit,
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onPaidEvent: AdRevenue.reporter(AdFormat.banner),
        onAdLoaded: (ad) async {
          final real = await (ad as BannerAd).getPlatformAdSize();
          if (!mounted) {
            unawaited(ad.dispose());
            return;
          }
          setState(() {
            _ad = ad;
            _size = real ?? size;
          });
        },
        onAdFailedToLoad: (ad, e) {
          logAdLoadFailure('inline', e);
          unawaited(ad.dispose());
          _retryLater(width);
        },
      ),
    );
    try {
      await ad.load();
    } on Object catch (e) {
      debugPrint('[ads] inline load threw: $e');
      unawaited(ad.dispose());
      _retryLater(width);
    }
  }

  @override
  void dispose() {
    _retry.cancel();
    unawaited(_ad?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (!ref.watch(adsAllowedProvider)) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, box) {
        if (!_asked && box.maxWidth.isFinite && box.maxWidth > 0) {
          unawaited(_load(box.maxWidth));
        }
        final ad = _ad;
        final size = _size;
        if (ad == null || size == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: ZadSpacing.sm),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                context.l10n.adInlineLabel,
                style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
              ),
              const SizedBox(height: ZadSpacing.xs),
              SizedBox(
                height: inlineAdHeight(size.height),
                child: AdWidget(ad: ad),
              ),
            ],
          ),
        );
      },
    );
  }
}
