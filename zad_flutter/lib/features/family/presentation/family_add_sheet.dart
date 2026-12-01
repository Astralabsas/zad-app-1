/// «ضيف حد للعيلة»: the one door for bringing someone in — the invite code,
/// the invite link to share, and joining another family with a code. Until
/// the server makes whoever adds a person their guardian (E27c) it is the
/// same invite the family card used to hold.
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
import 'package:zad/shared/family/application/family_format.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';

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
  builder: (sheet) {
    final l = sheet.l10n;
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
            padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.gutter),
            child: ZadSheetHero(
              art: ZadArt.icon(ZadIconArt.family, size: 64),
              tint: ZadWorldColors.family,
              title: l.familyAddTitle,
            ),
          ),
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
                      'دعوة للانضمام إلى عائلتي على تطبيق زاد\n\n'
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
