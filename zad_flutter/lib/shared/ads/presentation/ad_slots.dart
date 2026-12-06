/// The two shapes every screen reuses to carry its share of ads (owner
/// 2026-12-06, docs/agent/ADS_POLICY.md): one inline banner at the end of a
/// reading page, and a native ad between the items of a long list.
///
/// Both render nothing unless `adsAllowedProvider` allows ads (kids mode,
/// child accounts, paid plans), take no room until an ad has loaded, and
/// are never put next to a button or inside a card.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/shared/ads/presentation/inline_ad.dart';
import 'package:zad/shared/ads/presentation/native_ad.dart';

/// One inline banner under the last item of a reading page.
class ZadPageEndAd extends StatelessWidget {
  /// Creates it.
  const new({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.only(top: ZadSpacing.md),
    child: ZadInlineAd(),
  );
}

/// [item] (the list's [index]th) followed by a native ad where
/// [nativeAdAfter] says one belongs: after the third item, then every sixth.
Widget withAdAfter(int index, Widget item) {
  if (!nativeAdAfter(index)) return item;
  return Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      item,
      const SizedBox(height: ZadSpacing.sm),
      const ZadNativeAd(),
    ],
  );
}

/// [items] with a native ad after the third and then every sixth, for lists
/// built as a plain `children` list.
List<Widget> withNativeAds(List<Widget> items) => <Widget>[
  for (var i = 0; i < items.length; i++) withAdAfter(i, items[i]),
];
