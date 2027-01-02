/// «خطة الشرا»: one tap asks Zad what to buy, where and where it is cheapest,
/// and opens the chat on the answer (owner, 2026-12-31: «مفيش زرار للخطط»).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/chat/application/chat_controller.dart';
import 'package:zad/shared/navigation/shell_navigation.dart';

/// The button.
class ShopPlanButton extends ConsumerWidget {
  /// Creates the button.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => FilledButton.icon(
    onPressed: () {
      unawaited(
        ref
            .read(chatControllerProvider.notifier)
            .send(context.l10n.shopPlanAsk),
      );
      ref.read(shellNavigationProvider.notifier).open(ShellTab.chat);
    },
    icon: const Icon(ZadIcons.shopping, size: 18),
    label: Text(context.l10n.shopPlanButton),
    style: FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(48),
      shape: const StadiumBorder(),
    ),
  );
}
