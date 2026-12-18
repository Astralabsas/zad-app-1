/// The home for a child or an elder: one card, the voice, nothing to type.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_pressable.dart';
import 'package:zad/core/design/components/zad_trailing_gap.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/domain/home_style.dart';
import 'package:zad/shared/home_mode/home_mode.dart';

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

/// Compact one-tap switcher across [HomeMode.current], [HomeMode.smart], and
/// [HomeMode.simple].
class HomeModeSwitcher extends StatelessWidget {
  /// Creates the switcher.
  const new({required this.mode, required this.onChanged, super.key});

  /// Active mode.
  final HomeMode mode;

  /// Called when the user picks another mode.
  final ValueChanged<HomeMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final items = <(HomeMode, String)>[
      (HomeMode.current, l.homeModeCurrent),
      (HomeMode.smart, l.homeModeSmart),
      (HomeMode.simple, l.homeModeSimple),
    ];
    return DecoratedBox(
      key: const ValueKey<String>('home-mode-switcher'),
      decoration: BoxDecoration(
        color: ZadColors.surface,
        borderRadius: BorderRadius.circular(ZadRadii.pill),
        border: Border.all(color: ZadColors.outline),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: <Widget>[
            for (final (value, label) in items)
              Expanded(
                child: _ModePill(
                  key: ValueKey<String>('home-mode-pill-${value.name}'),
                  label: label,
                  selected: mode == value,
                  onTap: () => onChanged(value),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ModePill extends StatelessWidget {
  const new({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    child: ZadPressable(
      onPressed: onTap,
      haptic: false,
      semanticLabel: label,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        constraints: const BoxConstraints(minHeight: 38),
        padding: const EdgeInsets.symmetric(
          horizontal: ZadSpacing.sm,
          vertical: ZadSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: selected ? ZadColors.forestEmerald : Colors.transparent,
          borderRadius: BorderRadius.circular(ZadRadii.pill),
        ),
        alignment: Alignment.center,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            style: ZadType.labelMedium.copyWith(
              color: selected ? Colors.white : ZadColors.inkMuted,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ),
      ),
    ),
  );
}

/// One big card; a tap anywhere on it opens the mic.
class SimpleHome extends StatelessWidget {
  /// Creates it.
  const new({
    required this.onOpenVoice,
    this.name = '',
    this.actions = const <SimpleAction>[],
    this.mode,
    this.onModeChanged,
    this.glance,
    super.key,
  });

  /// Big tiles under the mic («البسيط»); none for a child or an elder.
  final List<SimpleAction> actions;

  /// Opens the voice sheet.
  final VoidCallback? onOpenVoice;

  /// What to call them, or empty.
  final String name;

  /// Current home mode, shown with [onModeChanged] so users can switch out of
  /// Simple mode in one tap.
  final HomeMode? mode;

  /// Called when the user switches mode from Simple mode.
  final ValueChanged<HomeMode>? onModeChanged;

  /// Optional glance card (for parent accounts).
  final Widget? glance;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final hasSwitcher = mode != null && onModeChanged != null;
    final card = Semantics(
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
    );

    if (!hasSwitcher && glance == null) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(ZadSpacing.lg),
          child: Center(child: card),
        ),
      );
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(ZadSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (hasSwitcher) ...<Widget>[
              HomeModeSwitcher(mode: mode!, onChanged: onModeChanged!),
              const SizedBox(height: ZadSpacing.md),
            ],
            if (glance case final g?)
              ZadTrailingGap(gap: ZadSpacing.md, child: g),
            card,
          ],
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
