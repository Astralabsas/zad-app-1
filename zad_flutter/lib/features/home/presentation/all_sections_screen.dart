/// «كل الأقسام»: every section of [zadSections], one card per room with its
/// sections as rows: the picture, then the whole name.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/components/zad_pressable.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/home/presentation/sections_grid.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';

/// Opens the page over the shell.
Future<void> showAllSectionsScreen(BuildContext context) =>
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const AllSectionsScreen()),
    );

/// The page. [sections] is [zadSections] unless a test brings its own.
class AllSectionsScreen extends ConsumerWidget {
  /// Creates the page.
  const new({this.sections, super.key});

  /// The sections to draw; [zadSections] when null.
  final List<ZadSection>? sections;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = <ZadSection>[
      for (final s in sections ?? zadSections)
        if (s.visibleWhen?.call(ref) ?? true) s,
    ];
    final columns = _columns(context, all);
    final cards = <Widget>[
      for (final g in ZadSectionGroup.values)
        if (<ZadSection>[
              for (final s in all)
                if (s.group == g) s,
            ]
            case final inGroup when inGroup.isNotEmpty)
          _GroupCard(group: g, sections: inGroup, columns: columns),
    ];
    return Scaffold(
      backgroundColor: ZadColors.canvasTop,
      appBar: AppBar(title: Text(context.l10n.allSectionsTitle)),
      body: ListView.separated(
        padding: const EdgeInsets.all(ZadSpacing.lg),
        itemCount: cards.length,
        separatorBuilder: (_, _) => const SizedBox(height: ZadSpacing.md),
        itemBuilder: (_, i) => cards[i],
      ),
    );
  }
}

const double _kPicture = 40;

final TextStyle _nameStyle = ZadType.labelMedium.copyWith(
  fontSize: 14,
  fontWeight: FontWeight.w600,
  color: ZadColors.ink,
);

/// Two names a row, or one when a word of any name would be cut in half.
int _columns(BuildContext context, List<ZadSection> all) {
  final card = MediaQuery.sizeOf(context).width - 4 * ZadSpacing.lg;
  final room = (card - ZadSpacing.sm) / 2 - _kPicture - ZadSpacing.sm;
  for (final s in all) {
    final painter = TextPainter(
      text: TextSpan(text: s.label(context.l10n), style: _nameStyle),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final word = painter.minIntrinsicWidth;
    painter.dispose();
    if (word > room) return 1;
  }
  return 2;
}

class _GroupCard extends StatelessWidget {
  const new({
    required this.group,
    required this.sections,
    required this.columns,
  });

  final ZadSectionGroup group;
  final List<ZadSection> sections;
  final int columns;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(ZadSpacing.lg),
    decoration: BoxDecoration(
      color: ZadColors.surface,
      borderRadius: BorderRadius.circular(ZadRadii.cardLarge),
      border: Border.all(color: ZadColors.hairline),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          group.label(context.l10n),
          style: ZadType.titleSmall.copyWith(
            color: ZadColors.ink,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: ZadSpacing.xs),
        for (var i = 0; i < sections.length; i += columns)
          Row(
            spacing: ZadSpacing.sm,
            children: <Widget>[
              for (var c = 0; c < columns; c++)
                Expanded(
                  child: i + c < sections.length
                      ? _SectionRow(sections[i + c])
                      : const SizedBox.shrink(),
                ),
            ],
          ),
      ],
    ),
  );
}

class _SectionRow extends StatelessWidget {
  const new(this.section);

  final ZadSection section;

  @override
  Widget build(BuildContext context) {
    final art = sectionArtOf(section);
    final label = section.label(context.l10n);
    return ZadPressable(
      semanticLabel: label,
      onPressed: () {
        // The page leaves first: a tab section switches the tab under it.
        final host = Navigator.of(context).context;
        Navigator.of(context).maybePop();
        unawaited(section.open(host));
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          spacing: ZadSpacing.sm,
          children: <Widget>[
            Container(
              width: _kPicture,
              height: _kPicture,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: section.accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: art == null
                  ? Icon(section.icon, size: 22, color: section.accent)
                  : ZadArt.icon(art, size: 26),
            ),
            Expanded(child: Text(label, style: _nameStyle)),
          ],
        ),
      ),
    );
  }
}
