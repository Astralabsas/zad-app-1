/// Look picker widget for choosing Zad design looks.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/zad_look.dart';

/// Widget for selecting one of the available [ZadLook] options.
class ZadLookPicker extends StatelessWidget {
  /// Creates a [ZadLookPicker].
  const new({
    required this.selected,
    required this.onChanged,
    required this.label,
    super.key,
  });

  /// The currently selected look.
  final ZadLook selected;

  /// Callback when a look is tapped.
  final ValueChanged<ZadLook> onChanged;

  /// Returns the display label for a given look.
  final String Function(ZadLook) label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: ZadLook.values.map((look) {
        final isSelected = look == selected;
        final tokens = zadLookTokens(look);

        return Semantics(
          selected: isSelected,
          button: true,
          label: label(look),
          child: GestureDetector(
            key: ValueKey('look-${look.name}'),
            behavior: HitTestBehavior.opaque,
            onTap: () => onChanged(look),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: tokens.bg,
                      borderRadius: BorderRadius.circular(16),
                      border: isSelected
                          ? Border.all(color: tokens.accent, width: 2)
                          : null,
                    ),
                    child: Center(
                      child: Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          color: tokens.accent,
                          shape: BoxShape.circle,
                        ),
                        child: isSelected
                            ? Icon(
                                Icons.check,
                                size: 12,
                                color: tokens.onAccent,
                              )
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(label(look)),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
