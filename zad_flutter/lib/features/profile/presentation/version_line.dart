/// «الإصدار 1.1.4» at the foot of settings. To a customer it is only that;
/// support taps it [kSupportTaps] times in a row to open the diagnostics.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/support/support_tools.dart';

/// The installed app's version name.
final appVersionProvider = FutureProvider<String>(
  (ref) async => (await PackageInfo.fromPlatform()).version,
);

/// A pause longer than this starts the count again.
const Duration _gap = Duration(seconds: 2);

/// The version line.
class VersionLine extends ConsumerStatefulWidget {
  /// Creates the line.
  const new({super.key});

  @override
  ConsumerState<VersionLine> createState() => _VersionLineState();
}

class _VersionLineState extends ConsumerState<VersionLine> {
  int _taps = 0;
  Timer? _reset;

  @override
  void dispose() {
    _reset?.cancel();
    super.dispose();
  }

  void _tap() {
    _reset?.cancel();
    if (++_taps < kSupportTaps) {
      _reset = Timer(_gap, () => _taps = 0);
      return;
    }
    _taps = 0;
    ref.read(supportUnlockProvider.notifier).unlock();
    ScaffoldMessenger.maybeOf(
      context,
    )?.showSnackBar(SnackBar(content: Text(context.l10n.settingsSupportOpen)));
  }

  @override
  Widget build(BuildContext context) {
    final version = ref.watch(appVersionProvider).asData?.value;
    if (version == null) return const SizedBox.shrink();
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _tap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: ZadSpacing.lg),
        child: Text(
          context.l10n.settingsVersion(version),
          textAlign: TextAlign.center,
          style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
        ),
      ),
    );
  }
}
