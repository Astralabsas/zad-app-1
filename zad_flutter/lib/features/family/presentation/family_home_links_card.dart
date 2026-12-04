/// «بيوت مربوطة» on the family screen (E29): make or enter a link code, see
/// the linked homes, unlink. The server decides who may; this only draws.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/sync/sync_failure.dart';
import 'package:zad/core/design/components/zad_field_dialog.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/family/data/custody_remote.dart';
import 'package:zad/shared/family/data/family_links_remote.dart';
import 'package:zad/shared/worlds/world_card.dart';

/// The card. Draws nothing without an answer, or with nothing to show.
class FamilyHomeLinksCard extends ConsumerStatefulWidget {
  /// Creates it.
  const new({super.key});

  @override
  ConsumerState<FamilyHomeLinksCard> createState() => _CardState();
}

class _CardState extends ConsumerState<FamilyHomeLinksCard> {
  bool _busy = false;

  Future<void> _run(Future<void> Function(FamilyLinksRemote) action) async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await action(ref.read(familyLinksRemoteProvider));
    } on Object catch (e) {
      final reason = e is ServerRefusal ? e.reason : null;
      messenger.showSnackBar(
        SnackBar(
          content: Text(switch (reason) {
            'invalid_code' => l.familyLinksInvalidCode,
            'code_used' => l.familyLinksUsedCode,
            'code_expired' => l.familyLinksExpiredCode,
            'self_link' => l.familyLinksSelf,
            'already_linked' => l.familyLinksAlready,
            'too_many_attempts' => l.familyLinksTooMany,
            'too_many_codes' => l.familyLinksTooManyCodes,
            _ => l.familyLinksFailed,
          }),
        ),
      );
    }
    if (!mounted) return;
    setState(() => _busy = false);
    // Unlinking stops a custody schedule: that card reads again too.
    ref
      ..invalidate(familyLinksProvider)
      ..invalidate(familyCustodyProvider);
  }

  Future<void> _enter() async {
    final l = context.l10n;
    final code = await showFieldDialog<String>(
      context: context,
      initial: const <String>[''],
      builder: (c, fields) => AlertDialog(
        scrollable: true,
        title: Text(l.familyLinksEnter),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(l.familyLinksNote, style: ZadType.bodySmall),
            const SizedBox(height: ZadSpacing.sm),
            TextField(
              controller: fields.single,
              autofocus: true,
              autocorrect: false,
              textDirection: TextDirection.ltr,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(labelText: l.familyLinksCodeLabel),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(c).pop(),
            child: Text(l.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(c).pop(fields.single.text.trim()),
            child: Text(l.familyLinksLink),
          ),
        ],
      ),
    );
    if (code == null || code.isEmpty || !mounted) return;
    await _run((r) => r.accept(code));
  }

  Future<void> _unlink(HomeLink link) async {
    final l = context.l10n;
    if (link.active) {
      final sure = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          content: Text(l.familyLinksUnlinkAsk),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(c).pop(false),
              child: Text(l.commonCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(c).pop(true),
              child: Text(l.familyLinksUnlink),
            ),
          ],
        ),
      );
      if (!(sure ?? false) || !mounted) return;
    }
    await _run((r) => r.revoke(link.id));
  }

  /// The owner's explicit tap: one switch per named adult of that home.
  Future<void> _pickMedicineViewers(String linkId) => showDialog<void>(
    context: context,
    builder: (c) => Consumer(
      builder: (c, ref, _) {
        final l = c.l10n;
        final people =
            ref.watch(familyLinkMedicinesProvider).value?.people[linkId] ??
            const <LinkPerson>[];
        return AlertDialog(
          scrollable: true,
          title: Text(l.familyLinksMeds),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(l.familyLinksMedsNote, style: ZadType.bodySmall),
              for (final person in people)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(person.name ?? l.familyLinksSomeone),
                  value: person.shared,
                  onChanged: (on) async {
                    final messenger = ScaffoldMessenger.of(context);
                    final failed = context.l10n.familyLinksFailed;
                    try {
                      await ref
                          .read(familyLinksRemoteProvider)
                          .shareMedicines(linkId, person.userId, on: on);
                    } on Object {
                      messenger.showSnackBar(SnackBar(content: Text(failed)));
                    }
                    if (c.mounted) ref.invalidate(familyLinkMedicinesProvider);
                  },
                ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(c).pop(),
              child: Text(MaterialLocalizations.of(c).closeButtonLabel),
            ),
          ],
        );
      },
    ),
  );

  Future<void> _copy(String code) async {
    final messenger = ScaffoldMessenger.of(context);
    final copied = context.l10n.familyLinksCopied;
    await Clipboard.setData(ClipboardData(text: code));
    messenger.showSnackBar(SnackBar(content: Text(copied)));
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(familyLinksProvider).value;
    if (data == null || (!data.canManage && data.links.isEmpty)) {
      return const SizedBox.shrink();
    }
    final l = context.l10n;
    // Absent while loading or refused: nothing about medicines is drawn.
    final meds = data.links.any((link) => link.active)
        ? ref.watch(familyLinkMedicinesProvider).value
        : null;
    final muted = ZadType.bodySmall.copyWith(color: ZadColors.inkMuted);
    final style = TextButton.styleFrom(
      minimumSize: const Size(44, 44),
      foregroundColor: ZadWorldColors.family,
    );

    Widget row(HomeLink link) {
      final code = link.code;
      final name = link.name;
      return Padding(
        padding: const EdgeInsets.only(top: ZadSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (link.active)
              Text(
                name == null
                    ? l.familyLinksOtherHome
                    : l.familyLinksWithName(name),
                style: ZadType.bodyLarge,
              )
            else ...<Widget>[
              if (code != null)
                Text(
                  code,
                  textDirection: TextDirection.ltr,
                  style: ZadType.titleSmall,
                ),
              Text(l.familyLinksWaiting, style: muted),
            ],
            if (link.active && (meds?.people.containsKey(link.id) ?? false))
              TextButton(
                style: style,
                onPressed: () => unawaited(_pickMedicineViewers(link.id)),
                child: Text(l.familyLinksMeds),
              ),
            if (data.canManage)
              Wrap(
                spacing: ZadSpacing.sm,
                children: <Widget>[
                  if (code != null)
                    TextButton(
                      style: style,
                      onPressed: () => unawaited(_copy(code)),
                      child: Text(l.familyLinksCopy),
                    ),
                  TextButton(
                    style: style,
                    onPressed: _busy ? null : () => unawaited(_unlink(link)),
                    child: Text(
                      link.active ? l.familyLinksUnlink : l.familyLinksDropCode,
                    ),
                  ),
                ],
              ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ZadSpacing.gutter,
        ZadSpacing.lg,
        ZadSpacing.gutter,
        0,
      ),
      child: ZadWorldCard(
        key: const ValueKey<String>('family-home-links'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(l.familyLinksTitle, style: ZadType.titleSmall),
            Text(l.familyLinksNote, style: muted),
            for (final link in data.links) row(link),
            if (meds != null && meds.sharedWithMe.isNotEmpty) ...<Widget>[
              const SizedBox(height: ZadSpacing.sm),
              Text(l.familyLinksMedsShared, style: ZadType.titleSmall),
              for (final share in meds.sharedWithMe) ...<Widget>[
                Text(
                  l.familyLinksMedsFrom(share.owner ?? l.familyLinksSomeone),
                  style: muted,
                ),
                if (share.medicines.isEmpty)
                  Text(l.familyLinksMedsNone, style: muted),
                for (final m in share.medicines)
                  Text(
                    <String>[
                      m.name,
                      ?m.dosage,
                      ?m.times,
                      if (m.forPerson != null)
                        l.familyLinksMedsFor(m.forPerson!),
                    ].join(' · '),
                    style: ZadType.bodyLarge,
                  ),
              ],
            ],
            if (data.canManage)
              Wrap(
                spacing: ZadSpacing.sm,
                children: <Widget>[
                  TextButton(
                    style: style,
                    onPressed: _busy
                        ? null
                        : () => unawaited(_run((r) => r.invite())),
                    child: Text(l.familyLinksCreate),
                  ),
                  TextButton(
                    style: style,
                    onPressed: _busy ? null : () => unawaited(_enter()),
                    child: Text(l.familyLinksEnter),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
