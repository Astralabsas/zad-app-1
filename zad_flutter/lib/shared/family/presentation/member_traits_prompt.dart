/// E33 7.1: asks an adult once whether the family admin may see what was
/// inferred about them. Answered or put away, it does not come back.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/family/data/member_traits_remote.dart';
import 'package:zad/shared/worlds/world_card.dart';

/// The card, or nothing. The server says who is an adult in a family and has
/// not decided; the caller keeps it out of kids mode.
class TraitConsentPrompt extends ConsumerStatefulWidget {
  /// For the signed-in [userId].
  const new({required this.userId, super.key});

  /// The account, which the "put away" mark is kept for.
  final String userId;

  @override
  ConsumerState<TraitConsentPrompt> createState() => _TraitConsentPromptState();
}

class _TraitConsentPromptState extends ConsumerState<TraitConsentPrompt> {
  String get _key => 'trait_consent_prompt_${widget.userId}';

  late bool _done = ref.read(localStoreProvider).device.get(_key) != null;

  void _putAway() {
    setState(() => _done = true);
    unawaited(ref.read(localStoreProvider).device.put(_key, '1'));
  }

  Future<void> _approve() async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.l10n.staplesNotSaved;
    try {
      await ref.read(memberTraitsRemoteProvider).consent('approved');
    } on Object catch (error) {
      debugPrint('trait consent not saved: $error');
      messenger.showSnackBar(SnackBar(content: Text(failed)));
      return;
    }
    if (!mounted) return;
    ref.invalidate(memberTraitsProvider(null));
    _putAway();
  }

  @override
  Widget build(BuildContext context) {
    if (_done) return const SizedBox.shrink();
    final m = ref.watch(memberTraitsProvider(null)).value;
    // `self` = an adult who has not stopped it; `canShare` = in a family.
    if (m == null ||
        !m.isMe ||
        m.inference != 'self' ||
        !m.canShare ||
        m.consent != null) {
      return const SizedBox.shrink();
    }
    final l = context.l10n;
    final style = TextButton.styleFrom(minimumSize: const Size(48, 48));
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ZadSpacing.gutter,
        0,
        ZadSpacing.gutter,
        ZadSpacing.md,
      ),
      child: ZadWorldCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(l.traitPromptTitle, style: ZadType.titleSmall),
            const SizedBox(height: ZadSpacing.xs),
            Text(
              l.traitPromptBody,
              style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
            ),
            Wrap(
              children: <Widget>[
                TextButton(
                  style: style,
                  onPressed: () => unawaited(_approve()),
                  child: Text(l.traitCardApprove),
                ),
                TextButton(
                  style: style,
                  onPressed: _putAway,
                  child: Text(l.traitPromptKeep),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
