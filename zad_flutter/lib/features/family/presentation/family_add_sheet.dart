/// «ضيف حد للعيلة»: the one door for bringing someone in — the invite code,
/// the invite link to share, and joining another family with a code. Until
/// the server makes whoever adds a person their guardian (E27c) it is the
/// same invite the family card used to hold.
///
/// The «who are you adding?» pick is local only: it words the share text and
/// nothing is sent to the server. E27c makes the kind a real server field.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:zad/core/design/components/zad_sheet_hero.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/family_dialogs.dart';
import 'package:zad/shared/companion/domain/companion_catalog.dart';
import 'package:zad/shared/family/application/family_format.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';

/// What kind of person is being added.
enum FamilyAddKind {
  /// Father.
  dad,

  /// Mother.
  mom,

  /// Son.
  son,

  /// Daughter.
  daughter,

  /// Grandparent.
  elder,
}

CompanionLook _lookOf(FamilyAddKind k) => switch (k) {
  FamilyAddKind.dad => const CompanionLook(outfit: CompanionOutfit.shemagh),
  FamilyAddKind.mom => const CompanionLook(persona: CompanionPersona.fella),
  FamilyAddKind.son => const CompanionLook(
    persona: CompanionPersona.felfool,
    outfit: CompanionOutfit.gradCap,
  ),
  FamilyAddKind.daughter => const CompanionLook(
    persona: CompanionPersona.toota,
  ),
  FamilyAddKind.elder => const CompanionLook(persona: CompanionPersona.maamoul),
};

/// The chip row that picks who is being added.
class FamilyKindPicker extends StatelessWidget {
  /// Creates it.
  const new({required this.selected, required this.onPick, super.key});

  /// The current pick.
  final FamilyAddKind selected;

  /// Called with the tapped kind.
  final ValueChanged<FamilyAddKind> onPick;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    String label(FamilyAddKind k) => switch (k) {
      FamilyAddKind.dad => l.familyAddKindDad,
      FamilyAddKind.mom => l.familyAddKindMom,
      FamilyAddKind.son => l.familyAddKindSon,
      FamilyAddKind.daughter => l.familyAddKindDaughter,
      FamilyAddKind.elder => l.familyAddKindElder,
    };
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: ZadSpacing.gutter,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(l.familyAddWho, style: ZadType.bodyLarge),
          const SizedBox(height: ZadSpacing.sm),
          Row(
            children: <Widget>[
              for (final k in FamilyAddKind.values)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: k == selected,
                    label: label(k),
                    child: InkWell(
                      key: ValueKey<String>('family-kind-${k.name}'),
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => onPick(k),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Container(
                              width: 52,
                              height: 52,
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: k == selected
                                      ? ZadWorldColors.family
                                      : Colors.transparent,
                                  width: 3,
                                ),
                              ),
                              child: ClipOval(
                                child: CompanionOrb(
                                  look: _lookOf(k),
                                  size: 48,
                                  animated: false,
                                ),
                              ),
                            ),
                            Text(
                              label(k),
                              style: ZadType.bodyLarge,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (k == selected)
                              const Icon(
                                Icons.check_circle_rounded,
                                size: 16,
                                color: ZadWorldColors.family,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Opens the sheet.
Future<void> showFamilyAddSheet(
  BuildContext context,
  WidgetRef ref,
  Family family,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (host) {
    var kind = FamilyAddKind.dad;
    return StatefulBuilder(
      builder: (sheet, setState) {
        final l = sheet.l10n;
        String kindWord() => switch (kind) {
          FamilyAddKind.dad => l.familyAddKindDad,
          FamilyAddKind.mom => l.familyAddKindMom,
          FamilyAddKind.son => l.familyAddKindSon,
          FamilyAddKind.daughter => l.familyAddKindDaughter,
          FamilyAddKind.elder => l.familyAddKindElder,
        };
        final code = family.inviteCode;
        Widget row(IconData icon, String label, VoidCallback run) => ListTile(
          minTileHeight: 56,
          leading: Icon(icon, color: ZadWorldColors.family),
          title: Text(label, style: ZadType.bodyLarge),
          trailing: Icon(Icons.chevron_left_rounded, color: ZadColors.inkMuted),
          onTap: () {
            Navigator.of(sheet).pop();
            run();
          },
        );
        return SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: ZadSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: ZadSpacing.gutter,
                ),
                child: ZadSheetHero(
                  art: ZadArt.icon(ZadIconArt.family, size: 64),
                  tint: ZadWorldColors.family,
                  title: l.familyAddTitle,
                ),
              ),
              FamilyKindPicker(
                selected: kind,
                onPick: (k) => setState(() => kind = k),
              ),
              const SizedBox(height: ZadSpacing.sm),
              row(
                ZadIcons.invite,
                l.familyActionInvite,
                () => unawaited(showInviteDialog(context, code)),
              ),
              row(
                ZadIcons.share,
                l.familyActionShare,
                () => unawaited(
                  SharePlus.instance.share(
                    ShareParams(
                      // l10n: data-begin
                      subject: 'مشاركة الدعوة',
                      text:
                          'دعوة (${kindWord()}) للانضمام إلى '
                          'عائلتي على تطبيق زاد\n\n'
                          'اضغط على الرابط التالي للانضمام فوراً '
                          'وفتح التطبيق:\n${inviteLink(code)}\n\n'
                          'كود الدعوة المباشر:\n$code',
                      // l10n: data-end
                    ),
                  ),
                ),
              ),
              row(
                ZadIcons.joinFamily,
                l.familyJoinButton,
                () => unawaited(showJoinFamilyDialog(context, ref)),
              ),
            ],
          ),
        );
      },
    );
  },
);
