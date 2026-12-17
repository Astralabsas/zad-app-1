/// Server-read strips for the home and the household: one line each, from
/// `zad_view_home` / `zad_view_house`. Like the world cards they render
/// nothing while loading, on failure or when there is nothing to say.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/worlds/application/world_views.dart';

class _Strip extends StatelessWidget {
  const new({required this.lines, required this.keyName});

  final List<({String text, bool alert})> lines;
  final String keyName;

  @override
  Widget build(BuildContext context) {
    if (lines.isEmpty) return const SizedBox.shrink();
    // One line that scrolls sideways: a wrapping strip grew to several rows
    // of chips and took the top of the page from the content under it.
    return SingleChildScrollView(
      key: Key(keyName),
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(
        horizontal: ZadSpacing.md,
        vertical: ZadSpacing.xs,
      ),
      child: Row(
        children: <Widget>[
          for (final line in lines)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: ZadSpacing.sm),
              child: Chip(
                label: Text(line.text, maxLines: 1),
                backgroundColor: line.alert
                    ? ZadColors.terracottaRust.withValues(alpha: 0.12)
                    : null,
              ),
            ),
        ],
      ),
    );
  }
}

/// The home's server line: the threat text and the next appointment.
class HomeViewStrip extends ConsumerWidget {
  /// Creates the strip.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = ref.watch(homeViewProvider).value;
    if (v == null) return const SizedBox.shrink();
    final l = context.l10n;
    return _Strip(
      keyName: 'home-view-strip',
      lines: <({String text, bool alert})>[
        if (v.threat?.value case final t? when t.isNotEmpty)
          (text: t, alert: true),
        if (v.nextAppointment?.title case final t? when t.isNotEmpty)
          (text: l.wsNextAppointment(t), alert: false),
      ],
    );
  }
}

/// The household's server line: low stock, expiry and the next appointment.
class HouseViewStrip extends ConsumerWidget {
  /// Creates the strip.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = ref.watch(houseViewProvider).value;
    if (v == null) return const SizedBox.shrink();
    final l = context.l10n;
    // Match PantryView and PantryStatusCard's runningLow count instead of raw
    // zad_view_house.low_stock (which counts zero-quantity and ungrouped rows).
    final lowCount = ref.watch(
      pantryControllerProvider.select((p) => p.runningLow.length),
    );
    return _Strip(
      keyName: 'house-view-strip',
      lines: <({String text, bool alert})>[
        if (v.lowStock?.value != null && lowCount > 0)
          (text: '${l.wsLowStock}: $lowCount', alert: true),
        if (v.expiring7d?.value case final n? when n > 0)
          (text: l.wsExpiring7d(n.toInt()), alert: true),
        if (v.nextAppointment?.title case final t? when t.isNotEmpty)
          (text: l.wsNextAppointment(t), alert: false),
      ],
    );
  }
}
