/// The admin's «الطاقم والمشاوير» card on the family screen: add a driver (a
/// one-time code), assign a trip, cancel it, take the driver out.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/components/zad_field_dialog.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/staff/staff_remote.dart';
import 'package:zad/shared/worlds/world_card.dart';

/// Shown to the household's admin only (the caller checks).
class StaffCard extends ConsumerWidget {
  /// Creates the card for [familyId].
  const new({required this.familyId, super.key});

  /// The household.
  final String familyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final board = ref.watch(staffBoardProvider(familyId)).value;
    final remote = ref.read(staffRemoteProvider);

    Future<void> run(Future<void> Function() action) async {
      try {
        await action();
      } on Object {
        if (context.mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(l.staffFailed)));
        }
      }
      ref.invalidate(staffBoardProvider(familyId));
    }

    Future<void> addDriver() async {
      final name = await showFieldDialog<String>(
        context: context,
        initial: const <String>[''],
        builder: (c, f) => AlertDialog(
          title: Text(l.staffAddDriver),
          content: TextField(
            controller: f.single,
            decoration: InputDecoration(labelText: l.staffNameLabel),
          ),
          actions: <Widget>[
            FilledButton(
              onPressed: () => Navigator.of(c).pop(f.single.text.trim()),
              child: Text(l.staffSave),
            ),
          ],
        ),
      );
      if (name == null || !context.mounted) return;
      await run(() async {
        final code = await remote.invite(
          familyId,
          'driver',
          name.isEmpty ? null : name,
        );
        if (!context.mounted) return;
        await showDialog<void>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text(l.staffInviteTitle),
            content: SelectableText(l.staffInviteBody(code)),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(c).pop(),
                child: Text(l.staffClose),
              ),
            ],
          ),
        );
      });
    }

    Future<void> addTrip(StaffMember s) async {
      final fields = await showFieldDialog<List<String>>(
        context: context,
        initial: const <String>['', ''],
        builder: (c, f) => AlertDialog(
          title: Text(l.staffTripAdd),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(
                controller: f[0],
                decoration: InputDecoration(labelText: l.staffTripTitleLabel),
              ),
              TextField(
                controller: f[1],
                decoration: InputDecoration(labelText: l.staffTripPlaceLabel),
              ),
            ],
          ),
          actions: <Widget>[
            FilledButton(
              onPressed: () =>
                  Navigator.of(c)
                      .pop(<String>[f[0].text.trim(), f[1].text.trim()]),
              child: Text(l.staffSave),
            ),
          ],
        ),
      );
      if (fields == null || fields[0].isEmpty) return;
      await run(
        () => remote.addTrip(
          s.id,
          fields[0],
          fields[1].isEmpty ? null : fields[1],
        ),
      );
    }

    String kindLabel(String kind) => switch (kind) {
      'driver' => l.staffDriverLabel,
      'maid' => l.staffMaidLabel,
      _ => l.staffOtherLabel,
    };

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: ZadSpacing.gutter,
        vertical: ZadSpacing.sm,
      ),
      child: ZadWorldCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(l.staffAdminTitle, style: ZadType.titleMedium),
            for (final s in board?.staff ?? const <StaffMember>[]) ...<Widget>[
              const SizedBox(height: ZadSpacing.sm),
              Text(
                s.label == null
                    ? kindLabel(s.kind)
                    : '${kindLabel(s.kind)} · ${s.label}',
                style: ZadType.bodyLarge,
              ),
              if (!s.claimed && s.code != null)
                Text(
                  l.staffUnclaimed(s.code!),
                  style: ZadType.bodyMedium.copyWith(color: ZadColors.inkMuted),
                ),
              for (final t in board!.trips.where((t) => t.staffId == s.id))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(t.title),
                  subtitle: t.place == null ? null : Text(t.place!),
                  trailing: t.status == 'done'
                      ? const Icon(Icons.check)
                      : IconButton(
                          tooltip: l.staffTripCancel,
                          icon: const Icon(Icons.close),
                          onPressed: () => unawaited(
                            run(() => remote.setStatus(t.id, 'cancelled')),
                          ),
                        ),
                ),
              Wrap(
                spacing: ZadSpacing.xs,
                children: <Widget>[
                  if (s.claimed)
                    TextButton(
                      onPressed: () => unawaited(addTrip(s)),
                      child: Text(l.staffTripAdd),
                    ),
                  TextButton(
                    onPressed: () => unawaited(run(() => remote.remove(s.id))),
                    child: Text(l.staffRemove),
                  ),
                ],
              ),
            ],
            TextButton(
              onPressed: () => unawaited(addDriver()),
              child: Text(l.staffAddDriver),
            ),
          ],
        ),
      ),
    );
  }
}
