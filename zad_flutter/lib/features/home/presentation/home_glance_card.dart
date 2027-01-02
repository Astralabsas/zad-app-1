/// «نظرة سريعة» (plan 5.13): for the household head only, three rows at the
/// top of Home, each a dot, one line and a tap to the screen. Reads what Home
/// already loads (the family money view, the roster's missed doses, the family
/// stock); a source still loading or missing is grey, never a fake zero.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:zad/core/design/components/zad_pressable.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/market/domain/market.dart';
import 'package:zad/shared/navigation/destinations.dart';
import 'package:zad/shared/navigation/shell_navigation.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/worlds/application/family_stock_views.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/domain/family_roster.dart';
import 'package:zad/shared/worlds/world_card.dart';

/// Whether the signed-in account runs the family.
final Provider<bool> homeIsParentProvider = Provider<bool>(
  (ref) => ref.watch(familyControllerProvider.select((v) => v.isAdmin)),
);

/// Below this much available money the dot is yellow.
// shortcut: one fixed margin for every currency, make it relative to income.
const double kGlanceMoneyMargin = 100;

/// This many stock items short or expiring (or more) turn the home row red.
const int kGlanceHouseMany = 5;

/// The card; draws nothing for anyone but the family head.
class HomeGlanceCard extends ConsumerWidget {
  /// Creates the card.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(homeIsParentProvider)) return const SizedBox.shrink();
    final l = context.l10n;
    final fmt = NumberFormat('#,##0.##', 'en');

    final money = ref.watch(familyMoneyViewProvider);
    final moneyRow = money.when(
      loading: () => (_grey, l.homeGlanceLoading),
      error: (_, _) => (_grey, l.homeGlanceUnknown),
      data: (m) {
        if (m == null) return (_grey, l.homeGlanceUnknown);
        final cur = currencyLabel(
          m.currency,
          arabic: l.localeName.startsWith('ar'),
        );
        final a = '${fmt.format(m.available.abs())} $cur'.trim();
        if (m.available < 0) return (_red, l.homeGlanceMoneyNeg(a));
        if (m.available < kGlanceMoneyMargin) {
          return (_yellow, l.homeGlanceMoneyLow(a));
        }
        return (
          _green,
          l.homeGlanceMoneyOk('${fmt.format(m.balance)} $cur'.trim()),
        );
      },
    );

    final roster = ref.watch(familyRosterProvider);
    final healthRow = roster.when(
      loading: () => (_grey, l.homeGlanceLoading),
      error: (_, _) => (_grey, l.homeGlanceUnknown),
      data: (r) {
        final counts = <int>[
          for (final m in r?.members ?? const <RosterMember>[]) ?m.missedDoses,
        ];
        // Null for every member means the server hides it: unknown, not zero.
        if (counts.isEmpty) return (_grey, l.homeGlanceUnknown);
        final missed = counts.fold<int>(0, (a, b) => a + b);
        return missed > 0
            ? (_red, l.homeGlanceHealthMissed(missed))
            : (_green, l.homeGlanceHealthOk);
      },
    );

    final stock = ref.watch(familyStockProvider);
    final houseRow = stock.when(
      loading: () => (_grey, l.homeGlanceLoading),
      error: (_, _) => (_grey, l.homeGlanceUnknown),
      data: (s) {
        if (s == null) return (_grey, l.homeGlanceUnknown);
        final n = s.low + s.out + s.expiring;
        if (n == 0) return (_green, l.homeGlanceHouseOk);
        return (
          n >= kGlanceHouseMany ? _red : _yellow,
          l.homeGlanceHouseSome(n),
        );
      },
    );

    return ZadWorldCard(
      key: const ValueKey<String>('home-glance'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(l.homeGlanceTitle, style: ZadType.titleMedium),
          const SizedBox(height: ZadSpacing.xs),
          _Row(
            id: 'money',
            label: l.homeGlanceMoney,
            status: moneyRow,
            onTap: () =>
                ref.read(shellNavigationProvider.notifier).open(ShellTab.money),
          ),
          _Row(
            id: 'health',
            label: l.homeGlanceHealth,
            status: healthRow,
            onTap: () => unawaited(
              ZadScreens.showHouseholdSection(
                context,
                HouseholdSection.pharmacy,
              ),
            ),
          ),
          _Row(
            id: 'house',
            label: l.homeGlanceHouse,
            status: houseRow,
            onTap: () => unawaited(
              ZadScreens.showHouseholdSection(context, HouseholdSection.pantry),
            ),
          ),
        ],
      ),
    );
  }
}

typedef _Status = (Color, String);

Color get _grey => ZadColors.inkMuted;
Color get _yellow => ZadColors.mustardOchre;
Color get _red => ZadColors.terracottaRust;
Color get _green => ZadColors.green600;

class _Row extends StatelessWidget {
  const new({
    required this.id,
    required this.label,
    required this.status,
    required this.onTap,
  });

  final String id;
  final String label;
  final _Status status;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ZadPressable(
    onPressed: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(
        children: <Widget>[
          Container(
            key: ValueKey<String>('glance-dot-$id'),
            width: 12,
            height: 12,
            decoration: BoxDecoration(color: status.$1, shape: BoxShape.circle),
          ),
          const SizedBox(width: ZadSpacing.sm),
          Text(label, style: ZadType.labelLarge),
          const SizedBox(width: ZadSpacing.sm),
          Expanded(
            child: Text(
              status.$2,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: ZadType.bodyMedium.copyWith(color: ZadColors.inkMuted),
            ),
          ),
        ],
      ),
    ),
  );
}
