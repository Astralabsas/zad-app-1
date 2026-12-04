/// The status card at the top of a world: one headline number the server
/// cooked, up to three of its latest rows, and the quick actions it offers.
///
/// It draws what it is handed. It decides nothing — which number, which rows
/// and which actions all come from a `zad_view_*` answer.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/components/zad_appear.dart';
import 'package:zad/core/design/components/zad_pressable.dart';
import 'package:zad/core/design/foundation/glass_surface.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';

/// How a row reads.
enum WorldStatusTone {
  /// Plain.
  calm,

  /// Needs a look soon.
  warn,

  /// Needs action now.
  alert,
}

/// One row of the card.
class WorldStatusRow {
  /// Creates a row.
  const new({
    required this.title,
    this.trailing,
    this.tone = WorldStatusTone.calm,
  });

  /// The row's text.
  final String title;

  /// A short value at the end.
  final String? trailing;

  /// How loud.
  final WorldStatusTone tone;
}

/// One quick action.
class WorldStatusAction {
  /// Creates an action.
  const new({required this.label, required this.onTap});

  /// The button's text.
  final String label;

  /// What it does.
  final VoidCallback onTap;
}

/// The card.
class WorldStatusCard extends StatelessWidget {
  /// Creates the card.
  const new({
    required this.accent,
    required this.headline,
    required this.label,
    this.subtitle,
    this.rows = const <WorldStatusRow>[],
    this.actions = const <WorldStatusAction>[],
    super.key,
  });

  /// The most rows shown.
  static const int maxRows = 3;

  /// The most actions shown.
  static const int maxActions = 3;

  /// The world's colour.
  final Color accent;

  /// The big number, already formatted.
  final String headline;

  /// What the number counts.
  final String label;

  /// One line under it.
  final String? subtitle;

  /// The latest rows; only the first [maxRows] show.
  final List<WorldStatusRow> rows;

  /// The quick actions; only the first [maxActions] show.
  final List<WorldStatusAction> actions;

  Color _toneColor(WorldStatusTone t) => switch (t) {
    WorldStatusTone.calm => ZadColors.inkMuted,
    WorldStatusTone.warn => ZadColors.mustardOchre,
    WorldStatusTone.alert => ZadColors.terracottaRust,
  };

  @override
  Widget build(BuildContext context) {
    final shown = rows.take(maxRows).toList();
    final buttons = actions.take(maxActions).toList();
    return ZadAppearOnEntry(
      child: ZadGlass(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Text(
                  headline,
                  key: const ValueKey<String>('world-status-headline'),
                  style: ZadType.headlineLarge.copyWith(color: accent),
                ),
                const SizedBox(width: ZadSpacing.sm),
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      label,
                      style: ZadType.titleSmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
            if (subtitle != null && subtitle!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: ZadSpacing.xs),
                child: Text(
                  subtitle!,
                  style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
                ),
              ),
            if (shown.isNotEmpty) ...<Widget>[
              const SizedBox(height: ZadSpacing.md),
              for (final r in shown)
                Padding(
                  padding: const EdgeInsets.only(bottom: ZadSpacing.xs),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: r.tone == WorldStatusTone.calm
                              ? accent.withValues(alpha: 0.5)
                              : _toneColor(r.tone),
                        ),
                      ),
                      const SizedBox(width: ZadSpacing.sm),
                      Expanded(
                        child: Text(
                          r.title,
                          style: ZadType.bodyMedium,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (r.trailing != null)
                        Text(
                          r.trailing!,
                          style: ZadType.labelMedium.copyWith(
                            color: _toneColor(r.tone),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
            if (buttons.isNotEmpty) ...<Widget>[
              const SizedBox(height: ZadSpacing.md),
              Wrap(
                spacing: ZadSpacing.sm,
                runSpacing: ZadSpacing.sm,
                children: <Widget>[
                  for (final a in buttons)
                    ZadPressable(
                      onPressed: a.onTap,
                      semanticLabel: a.label,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: ZadSpacing.lg,
                          vertical: ZadSpacing.sm,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(ZadRadii.chip),
                        ),
                        child: Text(
                          a.label,
                          style: ZadType.labelLarge.copyWith(color: accent),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
