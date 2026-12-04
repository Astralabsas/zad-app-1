/// E33 7.1: the traits of one member — what was written or said, what the
/// server worked out (with its source, date, "right" and "wrong"), and the
/// adult's own choice to share it or stop it.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:zad/core/design/components/zad_field_dialog.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/family/data/member_traits_remote.dart';

/// The card's content; the page wraps it in its own card.
class MemberTraitsCard extends ConsumerWidget {
  /// [memberId] is a `family_members.id`, or null for the account itself.
  const new({required this.memberId, super.key});

  /// Whose.
  final String? memberId;

  MemberTraitsRemote _remote(WidgetRef ref) =>
      ref.read(memberTraitsRemoteProvider);

  /// Runs a write, says when it was not saved, and reads again.
  Future<void> _write(
    BuildContext context,
    WidgetRef ref,
    Future<void> Function(MemberTraitsRemote remote) action,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.l10n.staplesNotSaved;
    try {
      await action(_remote(ref));
    } on Object catch (error) {
      debugPrint('member trait not saved: $error');
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    }
    if (context.mounted) ref.invalidate(memberTraitsProvider(memberId));
  }

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final l = context.l10n;
    final text = await showFieldDialog<String>(
      context: context,
      initial: <String>[''],
      builder: (dialog, fields) => AlertDialog(
        title: Text(l.traitCardAdd),
        content: TextField(
          controller: fields.first,
          autofocus: true,
          maxLength: 200,
          decoration: InputDecoration(hintText: l.traitCardAddHint),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(),
            child: Text(l.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(fields.first.text.trim()),
            child: Text(l.traitCardSave),
          ),
        ],
      ),
    );
    if (text == null || text.isEmpty || !context.mounted) return;
    await _write(context, ref, (r) => r.add(memberId, text));
  }

  String _line(BuildContext context, MemberTrait t) {
    final l = context.l10n;
    String text(String key) => '${t.data[key] ?? ''}';
    return switch (t.kind) {
      'spending' => l.traitCardSpending(
        text('category'),
        (t.data['share_pct'] as num?)?.toInt() ?? 0,
      ),
      'interest' => l.traitCardInterest(text('name')),
      'appointment' => l.traitCardAppointment(
        text('title'),
        text('recurrence'),
      ),
      _ =>
        t.source == 'subscriptions'
            ? l.traitCardSubscription(text('title'))
            : l.traitCardCommitment(text('title'), text('recurrence')),
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final quiet = ZadType.bodySmall.copyWith(color: ZadColors.inkMuted);
    final state = ref.watch(memberTraitsProvider(memberId));
    String day(DateTime d) =>
        DateFormat('d MMMM', context.dateLocale).format(d);
    Widget button(String label, VoidCallback onPressed) => TextButton(
      style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
      onPressed: onPressed,
      child: Text(label),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(l.traitCardTitle, style: ZadType.titleSmall),
        ...switch (state) {
          AsyncValue(hasError: true) => <Widget>[
            Text(l.staplesFailed, style: quiet),
          ],
          AsyncValue(value: final MemberTraits m) => <Widget>[
            Text(switch (m.inference) {
              'self' when m.consent == 'approved' => l.traitCardShared,
              'self' => l.traitCardPrivate,
              'shared' => l.traitCardSharedWithYou,
              'minor' => l.traitCardMinor,
              'no_account' => l.traitCardNoAccount,
              'stopped' => l.traitCardStopped,
              _ => l.traitCardNotApproved,
            }, style: quiet),
            const SizedBox(height: ZadSpacing.sm),
            if (m.facts.isEmpty && m.traits.isEmpty)
              Text(l.traitCardEmpty, style: quiet),
            for (final f in m.facts)
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(f.text, style: ZadType.bodyMedium),
                        Text(
                          l.traitCardFrom(
                            l.traitCardSource(f.source),
                            day(f.date),
                          ),
                          style: quiet,
                        ),
                      ],
                    ),
                  ),
                  if (f.canDelete)
                    IconButton(
                      tooltip: l.traitCardDelete,
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      icon: const Icon(ZadIcons.delete, size: 18),
                      onPressed: () => unawaited(
                        _write(context, ref, (r) => r.delete(f.id)),
                      ),
                    ),
                ],
              ),
            for (final t in m.traits) ...<Widget>[
              const SizedBox(height: ZadSpacing.sm),
              Text(_line(context, t), style: ZadType.bodyMedium),
              Text(
                l.traitCardFrom(
                  l.traitCardSource(t.source),
                  t.date == null ? '' : day(t.date!),
                ),
                style: quiet,
              ),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  if (t.confirmed)
                    Text(l.staplesConfirmed, style: quiet)
                  else
                    button(
                      l.staplesRight,
                      () => unawaited(
                        _write(
                          context,
                          ref,
                          (r) => r.judge(memberId, t.key, 'right'),
                        ),
                      ),
                    ),
                  button(
                    l.staplesWrong,
                    () => unawaited(
                      _write(
                        context,
                        ref,
                        (r) => r.judge(memberId, t.key, 'wrong'),
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (m.muted.isNotEmpty) ...<Widget>[
              const SizedBox(height: ZadSpacing.sm),
              Text(l.staplesMutedTitle, style: ZadType.labelLarge),
              for (final t in m.muted)
                Row(
                  children: <Widget>[
                    Expanded(child: Text(_line(context, t), style: quiet)),
                    button(
                      l.staplesRestore,
                      () => unawaited(
                        _write(
                          context,
                          ref,
                          (r) => r.judge(memberId, t.key, 'clear'),
                        ),
                      ),
                    ),
                  ],
                ),
            ],
            Wrap(
              children: <Widget>[
                if (m.canAdd)
                  button(l.traitCardAdd, () => unawaited(_add(context, ref))),
                if (m.isMe && m.inference != 'minor') ...<Widget>[
                  if (m.consent == null && m.canShare)
                    button(
                      l.traitCardApprove,
                      () => unawaited(
                        _write(context, ref, (r) => r.consent('approved')),
                      ),
                    ),
                  if (m.consent == 'approved')
                    button(
                      l.traitCardUnshare,
                      () => unawaited(
                        _write(context, ref, (r) => r.consent('clear')),
                      ),
                    ),
                  if (m.consent == 'stopped')
                    button(
                      l.traitCardResume,
                      () => unawaited(
                        _write(context, ref, (r) => r.consent('clear')),
                      ),
                    )
                  else
                    button(
                      l.traitCardStop,
                      () => unawaited(
                        _write(context, ref, (r) => r.consent('stopped')),
                      ),
                    ),
                ],
              ],
            ),
          ],
          _ => const <Widget>[LinearProgressIndicator()],
        },
      ],
    );
  }
}
