/// «ابعت رسالة»: one sheet to write to one member, several, or everyone.
///
/// There is no second message store. The words go through the family chat's
/// own send (`FamilyLifeController.send`), so they are one more message in the
/// family chat; a message to named people starts with their `@names`. The
/// sheet says so, and says «وصلت» only when the server accepted the write; a
/// refusal keeps the text and the choice and says it did not go.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/domain/family.dart';

/// Opens the sheet for [me] writing to [family].
Future<void> showFamilySendSheet(
  BuildContext context, {
  required Family family,
  required FamilyMember me,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  useSafeArea: true,
  builder: (_) => FamilySendSheet(family: family, me: me),
);

/// The sheet.
class FamilySendSheet extends ConsumerStatefulWidget {
  /// Creates it.
  const new({required this.family, required this.me, super.key});

  /// The family.
  final Family family;

  /// The viewer.
  final FamilyMember me;

  @override
  ConsumerState<FamilySendSheet> createState() => _SendSheetState();
}

class _SendSheetState extends ConsumerState<FamilySendSheet> {
  final TextEditingController _text = TextEditingController();
  final Set<String> _to = <String>{};
  bool _busy = false;
  bool _failed = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  List<FamilyMember> get _others => <FamilyMember>[
    for (final m in widget.family.members)
      if (m.id != widget.me.id) m,
  ];

  Future<void> _send() async {
    final body = _text.text.trim();
    if (body.isEmpty || _busy) return;
    final done = context.l10n.familySendDone;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final names = <String>[
      for (final m in _others)
        if (_to.contains(m.id)) '@${m.alias}',
    ];
    setState(() {
      _busy = true;
      _failed = false;
    });
    final ok = await ref
        .read(familyLifeControllerProvider.notifier)
        .send(names.isEmpty ? body : '${names.join(' ')} $body');
    if (!mounted) return;
    if (!ok) {
      setState(() {
        _busy = false;
        _failed = true;
      });
      return;
    }
    navigator.pop();
    messenger.showSnackBar(SnackBar(content: Text(done)));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          ZadSpacing.gutter,
          0,
          ZadSpacing.gutter,
          ZadSpacing.lg,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(l.familySendTitle, style: ZadType.titleMedium),
            const SizedBox(height: ZadSpacing.md),
            Text(
              l.familySendTo,
              style: ZadType.labelMedium.copyWith(color: ZadColors.inkMuted),
            ),
            const SizedBox(height: ZadSpacing.xs),
            Wrap(
              spacing: ZadSpacing.sm,
              children: <Widget>[
                ChoiceChip(
                  key: const ValueKey<String>('send-to-all'),
                  label: Text(l.familySendToAll),
                  selected: _to.isEmpty,
                  onSelected: _busy ? null : (_) => setState(_to.clear),
                ),
                for (final m in _others)
                  FilterChip(
                    key: ValueKey<String>('send-to-${m.id}'),
                    label: Text(m.alias),
                    selected: _to.contains(m.id),
                    onSelected: _busy
                        ? null
                        : (on) => setState(
                            () => on ? _to.add(m.id) : _to.remove(m.id),
                          ),
                  ),
              ],
            ),
            const SizedBox(height: ZadSpacing.md),
            TextField(
              key: const ValueKey<String>('send-text'),
              controller: _text,
              autofocus: true,
              minLines: 3,
              maxLines: 5,
              textInputAction: TextInputAction.newline,
              decoration: InputDecoration(hintText: l.familySendHint),
              onChanged: (_) => setState(() => _failed = false),
            ),
            const SizedBox(height: ZadSpacing.xs),
            Text(
              l.familySendNote,
              style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
            ),
            if (_failed)
              Padding(
                padding: const EdgeInsets.only(top: ZadSpacing.sm),
                child: Text(
                  l.familySendFailed,
                  key: const ValueKey<String>('send-failed'),
                  style: ZadType.bodyMedium.copyWith(
                    color: ZadColors.terracottaRust,
                  ),
                ),
              ),
            const SizedBox(height: ZadSpacing.md),
            SizedBox(
              height: 52,
              child: FilledButton(
                key: const ValueKey<String>('send-go'),
                style: FilledButton.styleFrom(
                  shape: const StadiumBorder(),
                  backgroundColor: ZadWorldColors.family,
                ),
                onPressed: _busy || _text.text.trim().isEmpty ? null : _send,
                child: Text(l.familySendAction),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
