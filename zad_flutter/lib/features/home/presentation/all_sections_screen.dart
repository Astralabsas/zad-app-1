/// «كل الأقسام»: every section of [zadSections], one card per room with a
/// four-column grid of soft tiles.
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
import 'package:zad/shared/navigation/touched_sections.dart';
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
    final all = sections ?? zadSections;
    final cards = <Widget>[
      for (final g in ZadSectionGroup.values)
        if (<ZadSection>[
              for (final s in all)
                if (s.group == g && (s.visibleWhen?.call(ref) ?? true)) s,
            ]
            case final inGroup when inGroup.isNotEmpty)
          _GroupCard(group: g, sections: inGroup),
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

class _GroupCard extends StatelessWidget {
  const new({required this.group, required this.sections});

  final ZadSectionGroup group;
  final List<ZadSection> sections;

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
        const SizedBox(height: ZadSpacing.md),
        for (var i = 0; i < sections.length; i += kSectionColumns)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : ZadSpacing.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (var c = 0; c < kSectionColumns; c++)
                  Expanded(
                    child: i + c < sections.length
                        ? _Tile(sections[i + c])
                        : const SizedBox.shrink(),
                  ),
              ],
            ),
          ),
      ],
    ),
  );
}

class _Tile extends ConsumerWidget {
  const new(this.section);

  final ZadSection section;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final art = sectionArtOf(section);
    final label = section.label(context.l10n);
    return ZadPressable(
      semanticLabel: label,
      onPressed: () {
        ref.read(touchedSectionsProvider.notifier).touch(section.id);
        // The page leaves first: a tab section switches the tab under it.
        final host = Navigator.of(context).context;
        Navigator.of(context).maybePop();
        unawaited(section.open(host));
      },
      child: Column(
        children: <Widget>[
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: section.accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(21),
            ),
            child: art == null
                ? Icon(section.icon, size: 26, color: section.accent)
                : ZadArt.icon(art, size: 36),
          ),
          const SizedBox(height: ZadSpacing.xs),
          Text(
            label,
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: ZadType.labelMedium.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: ZadColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}
