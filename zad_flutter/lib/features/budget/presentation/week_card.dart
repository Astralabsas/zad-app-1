/// «أسبوعي مع زاد»: the week against the one before, shared as a picture with
/// no amounts on it.
library;

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/budget/domain/week_summary.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/transactions/application/transactions_controller.dart';

/// The card; draws nothing in a week with no spending.
class WeekCard extends ConsumerStatefulWidget {
  /// Creates the card.
  const new({super.key});

  @override
  ConsumerState<WeekCard> createState() => _WeekCardState();
}

class _WeekCardState extends ConsumerState<WeekCard> {
  final GlobalKey _picture = GlobalKey();

  Future<void> _share(String title) async {
    final box =
        _picture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await box.toImage(pixelRatio: 3);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    await SharePlus.instance.share(
      ShareParams(
        text: title,
        files: <XFile>[
          XFile.fromData(data!.buffer.asUint8List(), mimeType: 'image/png'),
        ],
        fileNameOverrides: const <String>['zad_week.png'],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final week = summarizeWeek(
      ref.watch(transactionsControllerProvider.select((v) => v.rows)),
      ref.read(nowProvider)(),
      // The ISO code: rows in another currency are filtered out by it.
      currency: ref.watch(
        budgetControllerProvider.select((v) => v.snapshot?.currency),
      ),
    );
    if (week == null) return const SizedBox.shrink();
    final l = context.l10n;
    return ClipRRect(
      borderRadius: BorderRadius.circular(ZadRadii.cardLarge),
      child: ColoredBox(
        color: ZadColors.emeraldDeep,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            RepaintBoundary(
              key: _picture,
              child: ColoredBox(
                color: ZadColors.emeraldDeep,
                child: Padding(
                  padding: const EdgeInsets.all(ZadSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        l.weekCardTitle,
                        style: ZadType.labelMedium.copyWith(
                          color: ZadColors.mintGlow,
                        ),
                      ),
                      Text(
                        switch (week.changePct) {
                          null => l.weekFirst,
                          0 => l.weekSame,
                          final p when p < 0 => l.weekLess(-p),
                          final p => l.weekMore(p),
                        },
                        style: ZadType.titleMedium.copyWith(
                          color: Colors.white,
                        ),
                      ),
                      if (week.topCategory case final c?)
                        Text(
                          l.weekTop(c),
                          style: ZadType.bodyMedium.copyWith(
                            color: Colors.white70,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            TextButton.icon(
              key: const ValueKey<String>('week-share'),
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 48),
              ),
              onPressed: () => unawaited(_share(l.weekCardTitle)),
              icon: const Icon(Icons.share_rounded, size: 18),
              label: Text(l.weekShare),
            ),
          ],
        ),
      ),
    );
  }
}
