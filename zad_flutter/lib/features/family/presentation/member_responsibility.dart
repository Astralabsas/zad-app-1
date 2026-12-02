/// E27c, on a member's profile sheet: hand them a chore (with «اقتراح زاد»
/// ranking who suits it, the server's words and the father's decision), and
/// say their kind and birth year. The server decides who may and what the
/// ranking is; this only asks and shows. A child never sees any of it.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/family_dialogs.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/family_life.dart';
import 'package:zad/shared/worlds/world_card.dart';

/// The wire values `family_members.member_kind` accepts.
const List<String> kMemberKinds = <String>[
  'parent',
  'spouse',
  'child',
  'elder',
  'relative',
  'other',
];

/// The words for a stored member kind.
String memberKindLabel(BuildContext context, String? kind) {
  final l = context.l10n;
  return switch (kind) {
    'parent' => l.memberKindParent,
    'spouse' => l.memberKindSpouse,
    'child' => l.memberKindChild,
    'elder' => l.memberKindElder,
    'relative' => l.memberKindRelative,
    'other' => l.memberKindOther,
    _ => l.memberKindNone,
  };
}

/// The section.
class MemberResponsibilitySection extends ConsumerWidget {
  /// Creates it.
  const new({
    required this.member,
    required this.viewerIsAdmin,
    required this.viewerIsAdult,
    required this.viewerUserId,
    super.key,
  });

  /// Whose sheet it is.
  final FamilyMember member;

  /// The viewer administers the family.
  final bool viewerIsAdmin;

  /// The viewer is not a child.
  final bool viewerIsAdult;

  /// The viewer's account.
  final String viewerUserId;

  String _traitsLabel(BuildContext context) {
    final action = context.l10n.memberTraitsAction;
    if (member.memberKind == null && member.birthYear == null) return action;
    final kind = memberKindLabel(context, member.memberKind);
    final year = member.birthYear == null ? '' : ' · ${member.birthYear}';
    return '$action: $kind$year';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The responsible adult of a member is who invited them; an admin is
    // responsible for everyone. The server checks again.
    final responsible =
        viewerIsAdult && (viewerIsAdmin || member.invitedBy == viewerUserId);
    if (!responsible) return const SizedBox.shrink();
    final l = context.l10n;
    return ZadWorldCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            icon: const Icon(ZadIcons.chore),
            label: Text(l.memberAssignAction(member.alias)),
            onPressed: () =>
                unawaited(showAssignChoreSheet(context, assignee: member)),
          ),
          const SizedBox(height: ZadSpacing.sm),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
            icon: const Icon(ZadIcons.edit),
            label: Text(_traitsLabel(context)),
            onPressed: () => unawaited(
              showDialog<void>(
                context: context,
                builder: (_) => _TraitsDialog(member: member),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Opens the assign sheet with [assignee] chosen.
Future<void> showAssignChoreSheet(
  BuildContext context, {
  required FamilyMember assignee,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  useSafeArea: true,
  builder: (_) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
    child: _AssignSheet(initial: assignee),
  ),
);

class _AssignSheet extends ConsumerStatefulWidget {
  const new({required this.initial});

  final FamilyMember initial;

  @override
  ConsumerState<_AssignSheet> createState() => _AssignSheetState();
}

class _AssignSheetState extends ConsumerState<_AssignSheet> {
  final TextEditingController _title = TextEditingController();
  final TextEditingController _minutes = TextEditingController();
  late String _assignee = widget.initial.id;
  List<ChoreSuggestion>? _ranked;
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _minutes.dispose();
    super.dispose();
  }

  Future<void> _suggest() async {
    final l = context.l10n;
    if (_title.text.trim().isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.memberAssignTitleFirst)));
      return;
    }
    setState(() => _busy = true);
    final ranked = await ref
        .read(familyLifeControllerProvider.notifier)
        .suggestForChore(
          _title.text.trim(),
          minutes: choreMinutesInput(_minutes.text),
        );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (ranked != null) _ranked = ranked;
    });
  }

  Future<void> _send() async {
    final members =
        ref.read(familyControllerProvider).family?.members ??
        const <FamilyMember>[];
    final target = members.where((m) => m.id == _assignee).firstOrNull;
    if (target == null || _title.text.trim().isEmpty) return;
    setState(() => _busy = true);
    final ok = await ref
        .read(familyLifeControllerProvider.notifier)
        .assignChore(
          assignee: target,
          title: _title.text,
          minutes: choreMinutesInput(_minutes.text),
        );
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
    } else {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final ranked = _ranked;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(ZadSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(l.memberAssignSheetTitle, style: ZadType.titleMedium),
          const SizedBox(height: ZadSpacing.md),
          TextField(
            controller: _title,
            autofocus: true,
            decoration: InputDecoration(labelText: l.memberAssignTitleLabel),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: ZadSpacing.sm),
          TextField(
            controller: _minutes,
            keyboardType: TextInputType.number,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              labelText: l.choreMinutesLabel,
              hintText: l.choreMinutesHint,
            ),
          ),
          const SizedBox(height: ZadSpacing.md),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
            icon: const Icon(ZadIcons.assistant),
            label: Text(l.memberAssignSuggest),
            onPressed: _busy ? null : () => unawaited(_suggest()),
          ),
          if (ranked != null) ...<Widget>[
            const SizedBox(height: ZadSpacing.sm),
            Text(
              l.memberAssignSuggestHint,
              style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
            ),
            if (ranked.isEmpty)
              Padding(
                padding: const EdgeInsets.all(ZadSpacing.md),
                child: Text(l.memberAssignNoMembers),
              )
            else
              RadioGroup<String>(
                groupValue: _assignee,
                onChanged: (v) => setState(() => _assignee = v ?? _assignee),
                child: Column(
                  children: <Widget>[
                    for (final s in ranked)
                      RadioListTile<String>(
                        value: s.memberId,
                        contentPadding: EdgeInsets.zero,
                        title: Text(s.alias),
                        subtitle: Text(s.reason),
                      ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: ZadSpacing.lg),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
            onPressed: _busy || _title.text.trim().isEmpty
                ? null
                : () => unawaited(_send()),
            child: Text(l.memberAssignSend),
          ),
        ],
      ),
    );
  }
}

class _TraitsDialog extends ConsumerStatefulWidget {
  const new({required this.member});

  final FamilyMember member;

  @override
  ConsumerState<_TraitsDialog> createState() => _TraitsDialogState();
}

class _TraitsDialogState extends ConsumerState<_TraitsDialog> {
  late String? _kind = widget.member.memberKind;
  late final TextEditingController _year = TextEditingController(
    text: widget.member.birthYear?.toString() ?? '',
  );
  bool _busy = false;

  @override
  void dispose() {
    _year.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    final ok = await ref
        .read(familyLifeControllerProvider.notifier)
        .setMemberTraits(
          widget.member,
          kind: _kind,
          birthYear: int.tryParse(_year.text.trim()),
          // «غير محدد» and an empty year are an explicit clear.
          clearKind: _kind == null,
          clearBirthYear: int.tryParse(_year.text.trim()) == null,
        );
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
    } else {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AlertDialog(
      title: Text(l.memberTraitsAction),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          DropdownButtonFormField<String?>(
            initialValue: _kind,
            decoration: InputDecoration(labelText: l.memberTraitsKindLabel),
            items: <DropdownMenuItem<String?>>[
              DropdownMenuItem<String?>(child: Text(l.memberKindNone)),
              for (final k in kMemberKinds)
                DropdownMenuItem<String?>(
                  value: k,
                  child: Text(memberKindLabel(context, k)),
                ),
            ],
            onChanged: (v) => setState(() => _kind = v),
          ),
          const SizedBox(height: ZadSpacing.sm),
          TextField(
            controller: _year,
            keyboardType: TextInputType.number,
            textDirection: TextDirection.ltr,
            maxLength: 4,
            decoration: InputDecoration(labelText: l.memberTraitsBirthYear),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.commonCancel),
        ),
        FilledButton(
          onPressed: _busy ? null : () => unawaited(_save()),
          child: Text(l.memberTraitsSave),
        ),
      ],
    );
  }
}
