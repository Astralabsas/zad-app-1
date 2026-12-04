/// «ادمجهم» on a pantry row: one product written under two names becomes one
/// (`zad_product_merge`). The customer picks both and the name that stays.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/inventory/application/shopping_controller.dart';
import 'package:zad/shared/inventory/data/product_names_repository.dart';
import 'package:zad/shared/inventory/domain/inventory_item.dart';
import 'package:zad/shared/inventory/domain/product_names.dart';

/// The home's product answers as the device has them; none when the store is
/// not there (a test without it, or signed out).
ProductNames knownProductNames(WidgetRef ref) {
  try {
    return ref.read(productNamesRepositoryProvider).current();
  } on Object {
    return ProductNames.none;
  }
}

/// The other names [item] can be merged with: one per product key, never its
/// own (the server refuses a name merged with itself), and never a name the
/// home already answered «حاجتين مختلفين» to.
List<String> mergeCandidates(
  InventoryItem item,
  List<InventoryItem> all,
  ProductNames answers,
) {
  final seen = <String>{productKey(item.itemName)};
  return <String>[
    for (final other in all)
      if (seen.add(productKey(other.itemName)) &&
          !answers.areDifferent(item.itemName, other.itemName))
        other.itemName,
  ];
}

/// Asks which item [item] is the same as and which name stays, then merges.
/// A pair answered «different» is recorded and not offered again. True when
/// the merge happened.
Future<bool> showPantryMerge(
  BuildContext context,
  WidgetRef ref,
  InventoryItem item,
) async {
  final l = context.l10n;
  final messenger = ScaffoldMessenger.maybeOf(context);
  final names = mergeCandidates(
    item,
    ref.read(pantryControllerProvider).items,
    knownProductNames(ref),
  );
  final other = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheet) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(ZadSpacing.lg),
        children: <Widget>[
          Text(l.pantryMergeTitle(item.itemName), style: ZadType.titleSmall),
          for (final name in names)
            ListTile(
              key: ValueKey<String>('pantry-merge-with-$name'),
              contentPadding: EdgeInsets.zero,
              title: Text(name),
              onTap: () => Navigator.of(sheet).pop(name),
            ),
        ],
      ),
    ),
  );
  if (other == null || !context.mounted) return false;
  var different = false;
  final keep = await showDialog<String>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(l.pantryMergeKeepTitle),
      content: Text(l.pantryMergeKeepBody(item.itemName, other)),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(dialog).pop(),
          child: Text(l.commonCancel),
        ),
        TextButton(
          key: const ValueKey<String>('pantry-merge-not-same'),
          onPressed: () {
            different = true;
            Navigator.of(dialog).pop();
          },
          child: Text(l.pantryMergeNotSame),
        ),
        for (final name in <String>[item.itemName, other])
          FilledButton(
            key: ValueKey<String>('pantry-merge-keep-$name'),
            onPressed: () => Navigator.of(dialog).pop(name),
            child: Text(name),
          ),
      ],
    ),
  );
  if (different) {
    try {
      await ref.read(productNotSameProvider)(item.itemName, other);
    } on Object {
      messenger?.showSnackBar(
        SnackBar(content: Text(l.pantryMergeNotSameFailed)),
      );
      return false;
    }
    messenger?.showSnackBar(SnackBar(content: Text(l.pantryMergeNotSameDone)));
    return false;
  }
  if (keep == null) return false;
  try {
    await ref.read(productMergeProvider)(
      keep,
      keep == other ? item.itemName : other,
    );
  } on Object {
    messenger?.showSnackBar(SnackBar(content: Text(l.pantryMergeFailed)));
    return false;
  }
  messenger?.showSnackBar(SnackBar(content: Text(l.pantryMergeDone(keep))));
  // The pantry refresh reads the home's new product answer with it.
  await ref.read(pantryControllerProvider.notifier).refresh(force: true);
  await ref.read(shoppingControllerProvider.notifier).refresh();
  return true;
}
