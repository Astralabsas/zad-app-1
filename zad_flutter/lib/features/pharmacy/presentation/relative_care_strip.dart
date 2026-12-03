/// Who gets the reminders for relatives who have no app of their own: the
/// head picks one adult per relative, and the one picked accepts, refuses or
/// withdraws. Hidden when there is nothing to choose or answer.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_for_whom.dart';
import 'package:zad/shared/pharmacy/application/pharmacy_controller.dart';
import 'package:zad/shared/pharmacy/data/relatives_repository.dart';
import 'package:zad/shared/worlds/world_card.dart';

/// The strip.
class RelativeCareStrip extends ConsumerWidget {
  /// Creates it.
  const new({super.key});

  Future<void> _send(
    BuildContext context,
    WidgetRef ref,
    Future<bool> Function(RelativesRepository repository) write,
  ) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final failed = context.l10n.phCareFailed;
    final ok = await write(ref.read(relativesRepositoryProvider));
    if (!ok) messenger?.showSnackBar(SnackBar(content: Text(failed)));
    if (context.mounted) ref.invalidate(relativesViewProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(relativesViewProvider).value;
    if (view == null) return const SizedBox.shrink();
    final l = context.l10n;
    // A medicine still waiting in the outbox is not in the server's list yet.
    final people = view.canAssign
        ? distinctNames(<String?>[
            for (final p in view.people) p.person,
            for (final m in ref.watch(pharmacyControllerProvider).medicines)
              m.forPerson,
          ])
        : const <String>[];
    if (people.isEmpty && view.requests.isEmpty) return const SizedBox.shrink();
    final small = ZadType.labelSmall.copyWith(color: ZadColors.inkMuted);

    Widget person(String name) {
      final row = view.people
          .where((p) => p.person.toLowerCase() == name.toLowerCase())
          .firstOrNull;
      final chosen = view.adults.any((a) => a.userId == row?.responsibleId)
          ? row!.responsibleId!
          : '';
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(l.phCareFor(name), style: ZadType.bodyMedium),
              ),
              DropdownButton<String>(
                value: chosen,
                items: <DropdownMenuItem<String>>[
                  DropdownMenuItem<String>(value: '', child: Text(l.phTabMe)),
                  for (final a in view.adults)
                    DropdownMenuItem<String>(
                      value: a.userId,
                      child: Text(a.name),
                    ),
                ],
                onChanged: (v) => unawaited(
                  _send(
                    context,
                    ref,
                    (r) => r.setResponsible(name, (v ?? '').isEmpty ? null : v),
                  ),
                ),
              ),
            ],
          ),
          if (chosen.isNotEmpty)
            Text(switch (row?.status) {
              'accepted' => l.phCareAccepted,
              'declined' => l.phCareDeclined,
              _ => l.phCarePending,
            }, style: small),
        ],
      );
    }

    Widget request(CareRequest r) {
      final pending = r.status == 'pending';
      void answer({required bool accept}) => unawaited(
        _send(
          context,
          ref,
          (repo) => repo.respond(r.ownerId, r.person, accept: accept),
        ),
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            pending
                ? l.phCareRequest(r.ownerName ?? l.phCareOwner, r.person)
                : l.phCareMine(r.person),
            style: ZadType.bodyMedium,
          ),
          Wrap(
            spacing: ZadSpacing.sm,
            children: <Widget>[
              if (pending)
                FilledButton(
                  onPressed: () => answer(accept: true),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(64, 44),
                  ),
                  child: Text(l.phCareAccept),
                ),
              TextButton(
                onPressed: () => answer(accept: false),
                child: Text(pending ? l.phCareReject : l.phCareStop),
              ),
            ],
          ),
        ],
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: ZadSpacing.md),
      child: ZadWorldCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (final r in view.requests) request(r),
            if (people.isNotEmpty) ...<Widget>[
              Text(l.phCareTitle, style: ZadType.titleSmall),
              Text(l.phCareHint, style: small),
              for (final name in people) person(name),
            ],
          ],
        ),
      ),
    );
  }
}
