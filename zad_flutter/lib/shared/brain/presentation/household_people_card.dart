/// «مين معاك في البيت؟»: the short starter question (v2 1.2). A person is
/// written only when the customer fills all three and presses add.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/sync/sync_failure.dart';
import 'package:zad/core/design/components/zad_card.dart';
import 'package:zad/core/design/components/zad_field_dialog.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/bank/domain/bank_notification.dart';
import 'package:zad/shared/brain/data/household_people.dart';
import 'package:zad/shared/inventory/data/household_members.dart';

String _relationLabel(ZadL10n l, String relation) => switch (relation) {
  'spouse' => l.peopleRelationSpouse,
  'son' => l.introRoleSon,
  'daughter' => l.introRoleDaughter,
  'father' => l.introRoleFather,
  'mother' => l.introRoleMother,
  'brother' => l.peopleRelationBrother,
  'sister' => l.peopleRelationSister,
  'grandfather' => l.peopleRelationGrandfather,
  'grandmother' => l.peopleRelationGrandmother,
  _ => l.introRoleOther,
};

typedef _NewPerson = ({String name, String relation, int age});

/// The card; nothing at all for a minor's account.
class HouseholdPeopleCard extends ConsumerStatefulWidget {
  /// Creates the card.
  const new({super.key});

  @override
  ConsumerState<HouseholdPeopleCard> createState() => _CardState();
}

class _CardState extends ConsumerState<HouseholdPeopleCard> {
  bool _busy = false;

  Future<void> _write(
    Future<void> Function(HouseholdPeopleRepository) action,
  ) async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await action(ref.read(householdPeopleRepositoryProvider));
      if (mounted) {
        ref
          ..invalidate(householdPeopleProvider)
          ..invalidate(householdMembersProvider);
      }
    } on Object catch (error) {
      debugPrint('household person not saved: $error');
      final taken = error is ServerRefusal && error.reason == 'person_exists';
      messenger.showSnackBar(
        SnackBar(content: Text(taken ? l.peopleExists : l.peopleNotSaved)),
      );
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _add() async {
    String? relation;
    final person = await showFieldDialog<_NewPerson>(
      context: context,
      initial: <String>['', ''],
      builder: (context, fields) => StatefulBuilder(
        builder: (context, setDialog) {
          final l = context.l10n;
          final name = fields[0].text.trim();
          final age = int.tryParse(normalizeDigits(fields[1].text.trim()));
          final ready =
              name.isNotEmpty &&
              relation != null &&
              age != null &&
              age >= 0 &&
              age <= 120;
          return AlertDialog(
            scrollable: true,
            title: Text(l.peopleAdd),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                TextField(
                  key: const Key('person-name'),
                  controller: fields[0],
                  maxLength: 40,
                  onChanged: (_) => setDialog(() {}),
                  decoration: InputDecoration(
                    labelText: l.peopleName,
                    counterText: '',
                  ),
                ),
                TextField(
                  key: const Key('person-age'),
                  controller: fields[1],
                  keyboardType: TextInputType.number,
                  maxLength: 3,
                  onChanged: (_) => setDialog(() {}),
                  decoration: InputDecoration(
                    labelText: l.peopleAge,
                    counterText: '',
                  ),
                ),
                const SizedBox(height: ZadSpacing.md),
                Wrap(
                  spacing: ZadSpacing.sm,
                  runSpacing: ZadSpacing.sm,
                  children: <Widget>[
                    for (final r in householdRelations)
                      ChoiceChip(
                        label: Text(_relationLabel(l, r)),
                        selected: relation == r,
                        onSelected: (_) => setDialog(() => relation = r),
                      ),
                  ],
                ),
              ],
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l.peopleCancel),
              ),
              FilledButton(
                onPressed: ready
                    ? () =>
                          Navigator.of(context)
                              .pop((name: name, relation: relation!, age: age))
                    : null,
                child: Text(l.peopleConfirm),
              ),
            ],
          );
        },
      ),
    );
    if (person == null || !mounted) return;
    await _write(
      (repository) => repository.add(
        name: person.name,
        relation: person.relation,
        age: person.age,
      ),
    );
  }

  Future<void> _remove(HouseholdPerson person) async {
    final l = context.l10n;
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.peopleRemoveTitle(person.name)),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l.peopleCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l.peopleRemove),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    await _write((repository) => repository.remove(person.id));
  }

  @override
  Widget build(BuildContext context) {
    final people = ref.watch(householdPeopleProvider).value;
    if (people == null) return const SizedBox.shrink();
    final l = context.l10n;
    final muted = ZadType.labelSmall.copyWith(color: ZadColors.inkMuted);
    return Padding(
      padding: const EdgeInsets.only(bottom: ZadSpacing.md),
      child: ZadCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(l.peopleTitle, style: ZadType.titleSmall),
            Text(l.peopleHint, style: muted),
            const SizedBox(height: ZadSpacing.sm),
            if (people.isEmpty) Text(l.peopleEmpty, style: muted),
            for (final p in people)
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      <String>[
                        p.name,
                        if (p.relation case final r?) _relationLabel(l, r),
                        if (p.birthYear case final y?) l.peopleBorn('$y'),
                      ].join(' · '),
                      style: ZadType.bodyMedium,
                    ),
                  ),
                  if (!p.fromFamily)
                    IconButton(
                      tooltip: l.peopleRemove,
                      onPressed: _busy ? null : () => _remove(p),
                      icon: const Icon(Icons.close),
                    ),
                ],
              ),
            const SizedBox(height: ZadSpacing.sm),
            OutlinedButton.icon(
              onPressed: _busy ? null : _add,
              icon: const Icon(Icons.person_add_alt_1),
              label: Text(l.peopleAdd),
            ),
          ],
        ),
      ),
    );
  }
}
