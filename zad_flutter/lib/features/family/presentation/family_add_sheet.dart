/// «ضيف حد للعيلة»: the one door for bringing someone in — the invite code,
/// the invite link to share, and joining another family with a code. Until
/// the server makes whoever adds a person their guardian (E27c) it is the
/// same invite the family card used to hold.
///
/// The «who are you adding?» pick and the optional birth year word the invite
/// and say which `member_kind` the person is expected to be. The server holds
/// no pending invitee: whoever joins with the code is recorded as invited by
/// the one who issued it (E27c), and their kind and birth year are saved from
/// their profile once they are in (`zad_family_set_member_traits`).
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
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_format.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';
import 'package:zad/shared/worlds/world_card.dart';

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

/// The `family_members.member_kind` a [FamilyAddKind] stands for.
String memberKindOf(FamilyAddKind k) => switch (k) {
  FamilyAddKind.dad || FamilyAddKind.mom => 'parent',
  FamilyAddKind.son || FamilyAddKind.daughter => 'child',
  FamilyAddKind.elder => 'elder',
};

/// The birth year typed, or null when empty; [birthYearValid] says whether a
/// non-empty entry is a real year.
int? parseBirthYear(String text) => int.tryParse(text.trim());

/// Whether [text] is empty (it is optional) or a plausible year up to [now].
bool birthYearValid(String text, DateTime now) {
  if (text.trim().isEmpty) return true;
  final y = parseBirthYear(text);
  return y != null && y >= 1900 && y <= now.year;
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
  builder: (host) => _FamilyAddBody(family: family, ref: ref, host: context),
);

class _FamilyAddBody extends StatefulWidget {
  const new({required this.family, required this.ref, required this.host});

  final Family family;
  final WidgetRef ref;

  /// The page under the sheet: dialogs opened after the sheet closes use it.
  final BuildContext host;

  @override
  State<_FamilyAddBody> createState() => _FamilyAddBodyState();
}

class _FamilyAddBodyState extends State<_FamilyAddBody> {
  FamilyAddKind _kind = FamilyAddKind.dad;
  final TextEditingController _year = TextEditingController();

  @override
  void dispose() {
    _year.dispose();
    super.dispose();
  }

  bool get _isChild =>
      _kind == FamilyAddKind.son || _kind == FamilyAddKind.daughter;

  String _kindWord(ZadL10n l) => switch (_kind) {
    FamilyAddKind.dad => l.familyAddKindDad,
    FamilyAddKind.mom => l.familyAddKindMom,
    FamilyAddKind.son => l.familyAddKindSon,
    FamilyAddKind.daughter => l.familyAddKindDaughter,
    FamilyAddKind.elder => l.familyAddKindElder,
  };

  /// Records the kind and year with the server (it applies them when the
  /// person joins), then closes the sheet and runs [run]. A failure does not
  /// stop the invite: it says the details were not saved, and the shared
  /// code is the family's public one (joining by it waits for an admin).
  /// [run] gets the code to share: the person's own invite token when saved.
  Future<void> _close(void Function(String code) run) async {
    final messenger = ScaffoldMessenger.of(widget.host);
    final failed = ZadL10n.of(context).familyAddPrepareFailed;
    var saved = false;
    String? token;
    try {
      final answer = await widget.ref
          .read(familyLifeRemoteProvider)
          .prepareInvite(
            familyId: widget.family.id,
            kind: memberKindOf(_kind),
            birthYear: parseBirthYear(_year.text),
          );
      saved = answer['ok'] == true;
      token = saved ? answer['token'] as String? : null;
    } on Object {
      saved = false;
    }
    if (!mounted) return;
    Navigator.of(context).pop();
    if (!saved) messenger.showSnackBar(SnackBar(content: Text(failed)));
    run(token ?? widget.family.inviteCode);
  }

  /// Mints a new family code after asking: the old one stops working.
  Future<void> _rotate() async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(widget.host);
    final sure = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.familyRotateCode),
        content: Text(l.familyRotateCodeBody),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: Text(MaterialLocalizations.of(c).cancelButtonLabel),
          ),
          TextButton(
            onPressed: () => Navigator.of(c).pop(true),
            child: Text(l.familyRotateCode),
          ),
        ],
      ),
    );
    if (!(sure ?? false) || !mounted) return;
    final ok = await widget.ref
        .read(familyControllerProvider.notifier)
        .rotateInviteCode();
    // The sheet holds the old code, so it closes with the change.
    if (ok && mounted) Navigator.of(context).pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(ok ? l.familyRotateCodeDone : l.familyRotateCodeFailed),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final now = DateTime.now();
    final yearOk = birthYearValid(_year.text, now);
    final year = yearOk ? parseBirthYear(_year.text) : null;
    Widget row(IconData icon, String label, void Function(String code) run) =>
        ListTile(
          minTileHeight: 56,
          leading: Icon(icon, color: ZadWorldColors.family),
          title: Text(label, style: ZadType.bodyLarge),
          trailing: Icon(Icons.chevron_left_rounded, color: ZadColors.inkMuted),
          onTap: () => unawaited(_close(run)),
        );
    return SingleChildScrollView(
      padding: EdgeInsets.only(
        bottom: ZadSpacing.lg + MediaQuery.viewInsetsOf(context).bottom,
      ),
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
          FamilyKindPicker(
            selected: _kind,
            onPick: (k) => setState(() => _kind = k),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              ZadSpacing.gutter,
              ZadSpacing.md,
              ZadSpacing.gutter,
              0,
            ),
            child: TextField(
              key: const ValueKey<String>('family-add-birth-year'),
              controller: _year,
              keyboardType: TextInputType.number,
              textDirection: TextDirection.ltr,
              maxLength: 4,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: l.familyAddBirthYear,
                counterText: '',
                errorText: yearOk ? null : l.familyAddBirthYearBad,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              ZadSpacing.gutter,
              ZadSpacing.sm,
              ZadSpacing.gutter,
              ZadSpacing.sm,
            ),
            child: ZadWorldCard(
              child: Text(
                _isChild
                    ? '${l.familyAddResponsible}\n${l.familyAddChildNote}'
                    : l.familyAddResponsible,
                key: const ValueKey<String>('family-add-note'),
                style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.gutter),
            child: FilledButton.icon(
              key: const ValueKey<String>('family-add-send'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                backgroundColor: ZadWorldColors.family,
              ),
              icon: const Icon(ZadIcons.share, size: 20),
              label: Text(l.familyActionShare),
              onPressed: !yearOk
                  ? null
                  : () => unawaited(
                      _close(
                        (code) => unawaited(
                          SharePlus.instance.share(
                            ShareParams(
                              // l10n: data-begin
                              subject: 'مشاركة الدعوة',
                              text:
                                  'دعوة (${_kindWord(l)}'
                                  '${year == null ? '' : '، مواليد $year'}) '
                                  'للانضمام إلى عائلتي على تطبيق زاد\n\n'
                                  'اضغط على الرابط التالي للانضمام فوراً '
                                  'وفتح التطبيق:\n${inviteLink(code)}\n\n'
                                  'كود الدعوة المباشر:\n$code',
                              // l10n: data-end
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
          ),
          row(
            ZadIcons.invite,
            l.familyActionInvite,
            (c) => unawaited(showInviteDialog(widget.host, c)),
          ),
          row(
            ZadIcons.joinFamily,
            l.familyJoinButton,
            (_) => unawaited(showJoinFamilyDialog(widget.host, widget.ref)),
          ),
          if (widget.ref.read(familyControllerProvider).isAdmin)
            ListTile(
              key: const ValueKey<String>('family-rotate-code'),
              minTileHeight: 56,
              leading: const Icon(
                Icons.autorenew_rounded,
                color: ZadWorldColors.family,
              ),
              title: Text(l.familyRotateCode, style: ZadType.bodyLarge),
              onTap: () => unawaited(_rotate()),
            ),
        ],
      ),
    );
  }
}
