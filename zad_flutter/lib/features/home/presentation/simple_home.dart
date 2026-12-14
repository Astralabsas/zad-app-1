/// The home for a child or an elder: one card, the voice, nothing to type.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/domain/home_style.dart';

/// The signed-in member's home, from their own traits. Without a family or a
/// described member it is [HomeStyle.standard].
final homeStyleProvider = Provider<HomeStyle>((ref) {
  final view = ref.watch(familyControllerProvider);
  final me = view.family?.me(view.userId);
  if (me == null) return HomeStyle.standard;
  return homeStyleFor(
    memberKind: me.memberKind,
    birthYear: me.birthYear,
    thisYear: ref.watch(nowProvider)().year,
  );
});

/// One big card; a tap anywhere on it opens the mic.
class SimpleHome extends StatelessWidget {
  /// Creates it.
  const new({
    required this.onOpenVoice,
    this.name = '',
    this.actions = const <SimpleAction>[],
    super.key,
  });

  /// Big tiles under the mic («البسيط»); none for a child or an elder.
  final List<SimpleAction> actions;

  /// Opens the voice sheet.
  final VoidCallback? onOpenVoice;

  /// What to call them, or empty.
  final String name;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(ZadSpacing.lg),
        child: Center(
          child: Semantics(
            button: true,
            label: l.voiceTapMic,
            child: InkWell(
              key: const ValueKey<String>('simple-home-card'),
              borderRadius: BorderRadius.circular(32),
              onTap: onOpenVoice,
              child: Ink(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  vertical: ZadSpacing.xxl,
                  horizontal: ZadSpacing.lg,
                ),
                decoration: BoxDecoration(
                  color: ZadColors.surface,
                  borderRadius: BorderRadius.circular(32),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (name.isNotEmpty)
                      Text(
                        name,
                        textAlign: TextAlign.center,
                        style: ZadType.headlineLarge,
                      ),
                    const SizedBox(height: ZadSpacing.lg),
                    const Icon(Icons.mic, size: 96),
                    const SizedBox(height: ZadSpacing.lg),
                    Text(
                      l.voiceTapMic,
                      textAlign: TextAlign.center,
                      style: ZadType.headlineLarge,
                    ),
                    if (actions.isNotEmpty) ...<Widget>[
                      const SizedBox(height: ZadSpacing.lg),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: ZadSpacing.md,
                        runSpacing: ZadSpacing.md,
                        children: <Widget>[
                          for (final a in actions) _ActionTile(action: a),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One big tile of «البسيط».
@immutable
class SimpleAction {
  /// Creates it.
  const new({required this.icon, required this.label, required this.onTap});

  /// Its icon.
  final IconData icon;

  /// Its name.
  final String label;

  /// Opens it.
  final Future<void> Function(BuildContext context) onTap;
}

class _ActionTile extends StatelessWidget {
  const new({required this.action});

  final SimpleAction action;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: action.label,
    child: InkWell(
      key: const ValueKey<String>('simple-action'),
      borderRadius: BorderRadius.circular(24),
      onTap: () => unawaited(action.onTap(context)),
      child: Container(
        width: 140,
        padding: const EdgeInsets.all(ZadSpacing.md),
        decoration: BoxDecoration(
          color: ZadColors.surface,
          border: Border.all(color: ZadColors.inkMuted),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          children: <Widget>[
            Icon(action.icon, size: 56),
            const SizedBox(height: ZadSpacing.sm),
            Text(
              action.label,
              textAlign: TextAlign.center,
              style: ZadType.headlineLarge,
            ),
          ],
        ),
      ),
    ),
  );
}
