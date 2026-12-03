/// «خطة الإنقاذ»: shown only while the server says the money until payday does
/// not cover the essentials. It suggests; a tap on a payment that waits or is
/// uncovered opens the screen to decide it there. Nothing here moves money.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/home/data/rescue_plan_remote.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/worlds/world_card.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// The one-tap rescue plan.
class RescuePlanCard extends ConsumerWidget {
  /// Creates the card; [currency] labels the amounts.
  const new({this.currency, super.key});

  /// The account's currency, if known.
  final String? currency;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(rescuePlanProvider).value;
    if (plan == null) return const SizedBox.shrink();
    final l = context.l10n;
    String money(double v) =>
        '${NumberFormat('#,##0.##', 'en').format(v)} ${currency ?? ''}'.trim();

    final open = ZadScreens.worldScreen(ZadWorld.subs);

    Widget row(RescueItem i, {required bool opens}) {
      final line = Row(
        children: <Widget>[
          Expanded(child: Text(i.name, style: ZadType.bodyMedium)),
          const SizedBox(width: ZadSpacing.sm),
          Text(money(i.amount), style: ZadType.bodyMedium),
        ],
      );
      if (!opens || open == null) return line;
      return InkWell(
        onTap: () => unawaited(open(context)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: line,
        ),
      );
    }

    List<Widget> section(
      String title,
      List<RescueItem> items, {
      bool opens = false,
    }) => <Widget>[
      if (items.isNotEmpty) ...<Widget>[
        const SizedBox(height: ZadSpacing.sm),
        Text(title, style: ZadType.labelLarge),
        for (final i in items) row(i, opens: opens),
      ],
    ];

    return Padding(
      padding: const EdgeInsets.only(top: ZadSpacing.sm),
      child: ZadWorldCard(
        key: const ValueKey<String>('rescue-plan'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(l.rescuePlanTitle, style: ZadType.titleMedium),
            Text(
              l.rescuePlanHint,
              style: ZadType.labelMedium.copyWith(color: ZadColors.inkMuted),
            ),
            ...section(l.rescuePlanPayNow, plan.payNow),
            ...section(l.rescuePlanDefer, plan.defer, opens: true),
            ...section(l.rescuePlanUncovered, plan.uncovered, opens: true),
            if (plan.shortfall > 0) ...<Widget>[
              const SizedBox(height: ZadSpacing.sm),
              Text(
                l.rescuePlanShortfall(money(plan.shortfall)),
                style: ZadType.titleSmall.copyWith(
                  color: ZadColors.terracottaRust,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
