/// The look switcher at the top of the home page (old layout and Today).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/components/zad_pressable.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/zad_look.dart';
import 'package:zad/core/design/zad_look_setting.dart';
import 'package:zad/core/l10n/l10n.dart';

/// «شكل زاد» on the first page, outside settings; a tap saves at once.
class ZadLookSwitcher extends ConsumerWidget {
  /// Creates it.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(zadLookProvider);
    final l = context.l10n;
    String label(ZadLook look) => switch (look) {
      ZadLook.calm => l.zadLookCalm,
      ZadLook.luxe => l.zadLookLuxe,
      ZadLook.living => l.zadLookLiving,
    };
    return Container(
      key: const ValueKey<String>('top-look-switcher'),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: ZadColors.surface,
        borderRadius: BorderRadius.circular(ZadRadii.pill),
        border: Border.all(color: ZadColors.outline),
      ),
      child: Row(
        children: <Widget>[
          for (final look in ZadLook.values)
            Expanded(
              child: ZadPressable(
                key: ValueKey<String>('top-look-${look.name}'),
                onPressed: () => ref.read(zadLookProvider.notifier).set(look),
                haptic: false,
                semanticLabel: label(look),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  constraints: const BoxConstraints(minHeight: 40),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: selected == look
                        ? ZadColors.forestEmerald
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(ZadRadii.pill),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    label(look),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ZadType.labelMedium.copyWith(
                      color: selected == look
                          ? Colors.white
                          : ZadColors.inkMuted,
                      fontWeight: selected == look
                          ? FontWeight.w800
                          : FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
