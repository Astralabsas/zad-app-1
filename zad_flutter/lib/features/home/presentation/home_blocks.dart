/// Kotlin HomeScreen's blocks that had no Flutter counterpart yet: the
/// offline banner and the recent
/// transactions (`PremiumTransactionsRow`). Measures and strings are
/// Kotlin's.
library;

import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_sheet_hero.dart';
import 'package:zad/core/design/foundation/compose_shadow.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_extended_colors.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/transactions/application/transactions_controller.dart';
import 'package:zad/shared/transactions/domain/transaction.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';

/// Kotlin's `primary` — `ZadLuxe.emerald`.
Color get _emerald => ZadColors.forestEmerald;

/// Kotlin's `textPrimary`.
Color get _textPrimary => ZadColors.ink;

/// Kotlin's `onSurfaceVariant`.
Color get _onSurfaceVariant => ZadColors.inkMuted;

/// Kotlin's `textTertiary`.
Color get _textTertiary => ZadColors.textTertiary;

/// Kotlin's `warningColor` (`secondary`, ZadMustardOchre).
Color get _warning => ZadColors.mustardOchre;

/// Kotlin's `dangerColor` (`error`, ZadTerracottaRust).
Color get _danger => ZadColors.terracottaRust;

// ── offline ──────────────────────────────────────────────────────────────────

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

// ── recent transactions ──────────────────────────────────────────────────────

/// `PremiumTransactionsRow`: «أحدث المعاملات» with «عرض الكل», then the
/// three newest as 14dp white rows — name and relative day at the start,
/// the signed amount at the end.
class HomeRecentTransactions extends ConsumerWidget {
  /// Creates the block.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Kotlin filters out zero-amount rows (bank ads logged as 0) for display.
    final rows = ref.watch(
      transactionsControllerProvider.select((v) => v.rows),
    );
    final currency = ref.watch(
      budgetControllerProvider.select((v) => v.snapshot?.currency ?? ''),
    );
    final zone = ref.watch(accountTimeZoneProvider);
    final now = ref.read(nowProvider)();
    final recent = <ZadTransaction>[
      for (final r in rows)
        if (r.amount != 0) r,
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text(
              context.l10n.homeRecent,
              style: TextStyle(
                fontSize: 15,
                height: 22 / 15,
                fontWeight: FontWeight.w700,
                color: _textPrimary,
              ),
            ),
            GestureDetector(
              onTap: () => unawaited(_showFullLog(context, recent)),
              child: Text(
                context.l10n.commonSeeAll,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 22 / 12.5,
                  fontWeight: FontWeight.w600,
                  color: _emerald,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (recent.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: ZadColors.surface,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                ZadHeroArt(
                  art: ZadArt.icon(ZadIconArt.receipt, size: 64),
                  size: 80,
                ),
                const SizedBox(height: 8),
                Text(
                  context.l10n.homeRecentEmpty,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: _textTertiary),
                ),
              ],
            ),
          )
        else
          for (var i = 0; i < recent.length && i < 3; i++) ...<Widget>[
            if (i > 0) const SizedBox(height: 10),
            _TxRow(
              tx: recent[i],
              day: _relativeDay(recent[i].createdAt, now, zone, context.l10n),
              currency: currency,
            ),
          ],
      ],
    );
  }

  /// Kotlin's «السجل الكامل للمعاملات» dialog: every row, oldest first as
  /// Kotlin reverses its newest-first list, with the category under the
  /// title and the signed amount.
  static Future<void> _showFullLog(
    BuildContext context,
    List<ZadTransaction> rows,
  ) => showDialog<void>(
    context: context,
    builder: (dialogContext) {
      final scheme = Theme.of(dialogContext).colorScheme;
      final ext = dialogContext.zadExt;
      final list = rows.reversed.toList();
      return AlertDialog(
        title: Text(context.l10n.homeAllTransactions),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: list.length,
            itemBuilder: (_, i) {
              final tx = list[i];
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            tx.title,
                            style: ZadType.bodyMedium.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            tx.category ?? 'Other',
                            style: ZadType.labelSmall.copyWith(
                              color: const Color(0xFF888888),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '${tx.isExpense ? '-' : '+'}${tx.amount}',
                      style: ZadType.bodyMedium.copyWith(
                        fontWeight: FontWeight.bold,
                        color: tx.isExpense ? scheme.error : ext.success,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(context.l10n.commonClose),
          ),
        ],
      );
    },
  );

  /// اليوم / أمس / قبل N أيام, counted in the account's zone.
  static String _relativeDay(
    DateTime at,
    DateTime now,
    String zone,
    ZadL10n l10n,
  ) {
    final location = tz.getLocation(zone);
    final a = tz.TZDateTime.from(at.toUtc(), location);
    final b = tz.TZDateTime.from(now.toUtc(), location);
    final days = DateTime.utc(
      b.year,
      b.month,
      b.day,
    ).difference(DateTime.utc(a.year, a.month, a.day)).inDays;
    if (days <= 0) return l10n.dayToday;
    if (days == 1) return l10n.dayYesterday;
    return l10n.dayAgo(days);
  }
}

class _TxRow extends StatelessWidget {
  const new({required this.tx, required this.day, required this.currency});

  final ZadTransaction tx;
  final String day;
  final String currency;

  static final NumberFormat _format = NumberFormat('#,##0.##', 'en');

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: ZadColors.surface,
      borderRadius: BorderRadius.circular(14),
      boxShadow: kZadCardShadow,
    ),
    child: Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                tx.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 22 / 13.5,
                  fontWeight: FontWeight.w600,
                  color: _textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                day,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 22 / 11.5,
                  color: _textTertiary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '${tx.isExpense ? '-' : '+'}${_format.format(tx.amount)} $currency',
          maxLines: 1,
          style: TextStyle(
            fontSize: 14,
            height: 22 / 14,
            fontWeight: FontWeight.w700,
            color: tx.isExpense ? _danger : _emerald,
          ),
        ),
      ],
    ),
  );
}
