/// One section page template in the Lg9v look.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/zad_look.dart';

/// Navigation chip item representing a sibling section.
class ZadSectionSibling {
  /// Creates a [ZadSectionSibling].
  const new({required this.id, required this.label, required this.icon});

  /// Unique identifier of the section.
  final String id;

  /// Display label for the chip.
  final String label;

  /// Icon displayed in the chip.
  final IconData icon;
}

/// Summary metric figure item displayed in a card.
class ZadSectionFigure {
  /// Creates a [ZadSectionFigure].
  const new({required this.label, required this.value});

  /// Label describing the figure.
  final String label;

  /// Formatted value string.
  final String value;
}

/// A section page template styled according to [ZadLookTokens].
class ZadSectionPage extends StatelessWidget {
  /// Creates a [ZadSectionPage].
  const new({
    required this.tokens,
    required this.title,
    required this.siblings,
    required this.currentId,
    required this.onSibling,
    this.scene,
    this.figures = const [],
    this.rows = const [],
    this.actionLabel,
    this.onAction,
    super.key,
  });

  /// Design tokens for styling the page.
  final ZadLookTokens tokens;

  /// Section page title.
  final String title;

  /// List of sibling sections for top navigation chips.
  final List<ZadSectionSibling> siblings;

  /// Currently active sibling section id.
  final String currentId;

  /// Callback when a sibling section chip is selected.
  final ValueChanged<String> onSibling;

  /// Optional hero scene widget.
  final Widget? scene;

  /// Optional summary metric figures to display in cards.
  final List<ZadSectionFigure> figures;

  /// List of detail row widgets.
  final List<Widget> rows;

  /// Optional label for the bottom action button.
  final String? actionLabel;

  /// Optional callback for the bottom action button.
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final hasAction = actionLabel != null && onAction != null;

    return Scaffold(
      backgroundColor: tokens.bg,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (siblings.isNotEmpty)
                    SizedBox(
                      height: 44,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: siblings.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final s = siblings[index];
                          final selected = s.id == currentId;
                          final bg = selected ? tokens.accent : tokens.card;
                          final fg = selected ? tokens.onAccent : tokens.ink;
                          return GestureDetector(
                            key: ValueKey('sibling-${s.id}'),
                            onTap: () => onSibling(s.id),
                            child: Container(
                              constraints: const BoxConstraints(
                                minWidth: 44,
                                minHeight: 44,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              decoration: BoxDecoration(
                                color: bg,
                                borderRadius: BorderRadius.circular(22),
                              ),
                              alignment: Alignment.center,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(s.icon, size: 18, color: fg),
                                  const SizedBox(width: 8),
                                  Text(
                                    s.label,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: selected
                                          ? FontWeight.w600
                                          : FontWeight.normal,
                                      color: fg,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: 16),
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: tokens.ink,
                    ),
                  ),
                  if (scene != null) ...[const SizedBox(height: 16), scene!],
                  if (figures.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        for (var i = 0; i < figures.length; i++) ...[
                          if (i > 0) const SizedBox(width: 12),
                          Expanded(
                            child: Container(
                              key: ValueKey('figure-$i'),
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: tokens.card,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: tokens.line),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    figures[i].value,
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800,
                                      color: tokens.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    figures[i].label,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: tokens.dim,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                  if (rows.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: rows,
                    ),
                  ],
                ],
              ),
            ),
            if (hasAction)
              Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  height: 52,
                  width: double.infinity,
                  child: FilledButton(
                    key: const ValueKey('section-action'),
                    onPressed: onAction,
                    style: FilledButton.styleFrom(
                      backgroundColor: tokens.accent,
                      foregroundColor: tokens.onAccent,
                      minimumSize: const Size.fromHeight(52),
                    ),
                    child: Text(actionLabel!),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
