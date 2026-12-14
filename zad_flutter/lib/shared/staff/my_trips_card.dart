/// «مشاويري» on the home of a staff member: his trips and nothing else, plus
/// the box where he types the code a household gave him.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/staff/staff_remote.dart';
import 'package:zad/shared/worlds/world_card.dart';

/// Draws nothing unless this account is staff somewhere.
class MyTripsCard extends ConsumerWidget {
  /// Creates the card.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trips = ref.watch(myTripsProvider).value;
    if (trips == null) return const SizedBox.shrink();
    final l = context.l10n;
    Future<void> set(Trip t, String status) async {
      try {
        await ref.read(staffRemoteProvider).setStatus(t.id, status);
      } on Object {
        if (context.mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(l.staffFailed)));
        }
      }
      ref.invalidate(myTripsProvider);
    }

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: ZadSpacing.gutter,
        vertical: ZadSpacing.sm,
      ),
      child: ZadWorldCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(l.staffMyTripsTitle, style: ZadType.titleMedium),
            if (trips.isEmpty)
              Text(
                l.staffNoTrips,
                style: ZadType.bodyMedium.copyWith(color: ZadColors.inkMuted),
              ),
            for (final t in trips)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(t.title),
                subtitle: t.place == null ? null : Text(t.place!),
                trailing: t.status == 'done'
                    ? TextButton(
                        onPressed: () => unawaited(set(t, 'pending')),
                        child: Text(l.staffTripReopen),
                      )
                    : FilledButton(
                        onPressed: () => unawaited(set(t, 'done')),
                        child: Text(l.staffTripDone),
                      ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The code box, for someone who is not in a household yet.
class StaffClaimCard extends ConsumerStatefulWidget {
  /// Creates the card.
  const new({super.key});

  @override
  ConsumerState<StaffClaimCard> createState() => _ClaimState();
}

class _ClaimState extends ConsumerState<StaffClaimCard> {
  final TextEditingController _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _claim() async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(staffRemoteProvider).claim(_code.text.trim());
      _code.clear();
      ref.invalidate(myTripsProvider);
    } on Object {
      messenger.showSnackBar(SnackBar(content: Text(l.staffFailed)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return ZadWorldCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(l.staffClaimTitle, style: ZadType.titleSmall),
          const SizedBox(height: ZadSpacing.sm),
          TextField(
            controller: _code,
            textDirection: TextDirection.ltr,
            textCapitalization: TextCapitalization.characters,
            autocorrect: false,
            decoration: InputDecoration(labelText: l.staffClaimLabel),
          ),
          const SizedBox(height: ZadSpacing.sm),
          FilledButton(
            onPressed: () => unawaited(_claim()),
            child: Text(l.staffClaimButton),
          ),
        ],
      ),
    );
  }
}
