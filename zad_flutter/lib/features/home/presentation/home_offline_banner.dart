/// «مفيش نت» on Home: Kotlin's `OfflineBanner`, only while there is no network.
library;


import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/components/zad_sheet_hero.dart';
import 'package:zad/core/design/foundation/compose_shadow.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';

/// Kotlin's `textPrimary`.
Color get _textPrimary => ZadColors.ink;

/// Kotlin's `onSurfaceVariant`.
Color get _onSurfaceVariant => ZadColors.inkMuted;

/// Kotlin's `warningColor` (`secondary`, ZadMustardOchre).
Color get _warning => ZadColors.mustardOchre;

/// Whether any network interface is up — what Kotlin's `NetworkMonitor`
/// reports. Starts online, so a cold start does not flash the banner before
/// the first reading.
final StreamProvider<bool> homeOnlineProvider = StreamProvider<bool>((
  ref,
) async* {
  final connectivity = Connectivity();
  bool up(List<ConnectivityResult> r) =>
      r.any((x) => x != ConnectivityResult.none);
  yield up(await connectivity.checkConnectivity());
  yield* connectivity.onConnectivityChanged.map(up);
});

/// `OfflineBanner` + its 16dp gap, only while there is no network.
class HomeOfflineBanner extends ConsumerWidget {
  /// Creates the banner.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final online = ref.watch(homeOnlineProvider).value ?? true;
    if (online) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _warning.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(20),
          boxShadow: kZadCardShadow,
        ),
        child: Row(
          children: <Widget>[
            ZadHeroArt(
              art: ZadArt.icon(ZadIconArt.sleep, size: 48),
              size: 52,
              tint: _warning,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    context.l10n.homeOffline,
                    style: ZadType.bodyLarge.copyWith(
                      fontWeight: FontWeight.w700,
                      color: _textPrimary,
                    ),
                  ),
                  Text(
                    context.l10n.homeOfflineHint,
                    style: ZadType.labelMedium.copyWith(
                      color: _onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
