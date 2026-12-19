import 'package:flutter/material.dart';
import 'package:zad/core/design/components/zad_card.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/family/domain/chore_load.dart';

/// A card component displaying chore workload statistics for family members.
class ChoreLoadCard extends StatelessWidget {
  /// Creates a [ChoreLoadCard] instance.
  const new({required this.rows, super.key});

  /// The list of chore workload rows to display.
  final List<ChoreLoad> rows;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return const SizedBox.shrink();
    }

    var maxDoneMinutes = 0;
    for (final row in rows) {
      if (row.doneMinutes > maxDoneMinutes) {
        maxDoneMinutes = row.doneMinutes;
      }
    }

    return ZadCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            context.l10n.choreLoadTitle,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: ZadSpacing.md),
          for (var i = 0; i < rows.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(height: ZadSpacing.sm),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    rows[i].member.alias,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  context.l10n.choreLoadRow(
                    '${rows[i].done}',
                    '${rows[i].open}',
                  ),
                ),
              ],
            ),
            const SizedBox(height: ZadSpacing.sm),
            ExcludeSemantics(
              child: LinearProgressIndicator(
                value: maxDoneMinutes == 0
                    ? 0.0
                    : rows[i].doneMinutes / maxDoneMinutes,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
