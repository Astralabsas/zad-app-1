/// «لمين؟» on the add form: the people already known, with or without the app,
/// one tap each. A new name is still typed in the field under them.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_family_state.dart';
import 'package:zad/shared/pharmacy/application/pharmacy_controller.dart';
import 'package:zad/shared/pharmacy/data/relatives_repository.dart';

/// Names once each, ignoring case and spaces, in the order given.
List<String> distinctNames(Iterable<String?> names) {
  final seen = <String>{};
  return <String>[
    for (final n in names)
      if ((n?.trim() ?? '').isNotEmpty && seen.add(n!.trim().toLowerCase()))
        n.trim(),
  ];
}

/// The chips. Hidden when the customer is the only person known.
class ForWhomChips extends ConsumerWidget {
  /// Creates them.
  const new({required this.selected, required this.onPick, super.key});

  /// The name in the field; empty is the customer.
  final String selected;

  /// A chip was tapped; empty is the customer.
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final names = distinctNames(<String?>[
      for (final m in ref.watch(pharmacyControllerProvider).medicines)
        m.forPerson,
      for (final p
          in ref.watch(relativesViewProvider).value?.people ??
              const <CarePerson>[])
        p.person,
      for (final m in ref.watch(pharmacyOtherMembersProvider)) m.alias,
    ]);
    if (names.isEmpty) return const SizedBox.shrink();
    final current = selected.trim().toLowerCase();
    return Padding(
      padding: const EdgeInsets.only(bottom: ZadSpacing.sm),
      child: Wrap(
        spacing: ZadSpacing.sm,
        children: <Widget>[
          ChoiceChip(
            label: Text(context.l10n.phTabMe),
            selected: current.isEmpty,
            onSelected: (_) => onPick(''),
          ),
          for (final n in names)
            ChoiceChip(
              label: Text(n),
              selected: current == n.toLowerCase(),
              onSelected: (_) => onPick(n),
            ),
        ],
      ),
    );
  }
}
