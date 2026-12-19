/// «العيلة» as one world (ZadWorld.family): with no family, create one or
/// join by code; in one, a house with its people in the scene, one state
/// line (members, tasks ahead, requests waiting), the tabs — الشات, المهام,
/// الأعضاء, البقالة, and for a parent الأبناء and الأهداف — and the family's
/// own actions (invite, share, SOS, join).
///
/// The chat tab keeps the whole height: a compact header, the conversation
/// and the composer docked at the bottom. Every other tab is the world's
/// scroll — scene, tabs, body, links strip.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/family_add_sheet.dart';
import 'package:zad/features/family/presentation/family_chat_card.dart';
import 'package:zad/features/family/presentation/family_chat_screen.dart';
import 'package:zad/features/family/presentation/family_council_card.dart';
import 'package:zad/features/family/presentation/family_custody_card.dart';
import 'package:zad/features/family/presentation/family_dialogs.dart';
import 'package:zad/features/family/presentation/family_home_links_card.dart';
import 'package:zad/features/family/presentation/family_join_requests_card.dart';
import 'package:zad/features/family/presentation/family_lounge_card.dart';
import 'package:zad/features/family/presentation/family_person_merge_card.dart';
import 'package:zad/features/family/presentation/family_presence_card.dart';
import 'package:zad/features/family/presentation/family_scene.dart';
import 'package:zad/features/family/presentation/family_sections.dart';
import 'package:zad/features/family/presentation/family_stories.dart';
import 'package:zad/features/family/presentation/member_profile_page.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_format.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/family_life.dart';
import 'package:zad/shared/family/presentation/member_traits_prompt.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/staff/my_trips_card.dart';
import 'package:zad/shared/staff/staff_card.dart';
import 'package:zad/shared/worlds/presentation/family_stock_card.dart';
import 'package:zad/shared/worlds/world_card.dart';
import 'package:zad/shared/worlds/world_scaffold.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// Opens the screen on [initialTab] — 0 الشات, 1 المهام, 2 الأعضاء,
/// 3 البقالة (and, for a parent, 4 الأبناء, 5 الأهداف).
Future<void> showFamilyScreen(BuildContext context, {int initialTab = 0}) =>
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => FamilyScreen(initialTab: initialTab),
      ),
    );

/// The companion stands left of the house.
const ZadWorldZado _stand = ZadWorldZado(left: 30, top: 52, size: 140);

/// The screen.
class FamilyScreen extends ConsumerWidget {
  /// Creates the screen; [showFinancials] false is Kotlin's kids mode — no
  /// balances, goals, limits or rewards.
  const new({this.showFinancials = true, this.initialTab = 0, super.key});

  /// Whether money is shown.
  final bool showFinancials;

  /// The tab showing first, once the family has loaded.
  final int initialTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(familyControllerProvider);

    // Every refusal says why, in words — never a silent no.
    ref.listen<FamilyFailure?>(
      familyControllerProvider.select((v) => v.failure),
      (_, failure) {
        if (failure == null) return;
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      },
    );

    return switch (view.status) {
      InFamily(:final family) => _ActiveFamily(
        family: family,
        view: view,
        showFinancials: showFinancials,
        initialTab: initialTab,
      ),
      NoFamily() => _NoFamily(
        busy: view.isBusy,
        requestSent: view.joinRequestSent,
      ),
      _ => const _Loading(),
    };
  }
}

// ── Loading ─────────────────────────────────────────────────────────────────

class _Loading extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ZadWorldScaffold(
        world: ZadWorld.family,
        title: l.worldLabelFamily,
        stateLine: l.familyLoadingTitle,
        scene: (loop) => FamilyWorldScene(loop, members: 0),
        zado: _stand,
        onRefresh: ref.read(familyControllerProvider.notifier).refresh,
        slivers: <Widget>[
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.gutter),
            sliver: SliverList.list(
              children: <Widget>[
                ZadWorldCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(l.familyLoadingTitle, style: ZadType.titleMedium),
                      const SizedBox(height: ZadSpacing.xs),
                      Text(
                        l.familyLoadingMessage,
                        style: ZadType.bodyMedium.copyWith(
                          color: ZadColors.inkMuted,
                        ),
                      ),
                      const SizedBox(height: ZadSpacing.md),
                      TextButton(
                        onPressed: ref
                            .read(familyControllerProvider.notifier)
                            .refresh,
                        style: TextButton.styleFrom(
                          minimumSize: const Size(0, 44),
                          foregroundColor: ZadWorldColors.family,
                        ),
                        child: Text(l.familyRetry),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── No family yet ───────────────────────────────────────────────────────────

class _NoFamily extends ConsumerStatefulWidget {
  const new({required this.busy, this.requestSent = false});

  final bool busy;

  /// The public code was used; an admin has not answered.
  final bool requestSent;

  @override
  ConsumerState<_NoFamily> createState() => _NoFamilyState();
}

class _NoFamilyState extends ConsumerState<_NoFamily> {
  final TextEditingController _alias = TextEditingController();
  final TextEditingController _code = TextEditingController();

  @override
  void dispose() {
    _alias.dispose();
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final controller = ref.read(familyControllerProvider.notifier);
    // The code alone is enough: the server names a member without an alias
    // «فرد من العيلة». Requiring the alias left the button dead with the
    // alias field scrolled out of sight (owner's phone, 2026-10-30).
    final canJoin = _code.text.trim().isNotEmpty;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ZadWorldScaffold(
        world: ZadWorld.family,
        title: l.worldLabelFamily,
        stateLine: l.familyWorldNone,
        scene: (loop) => FamilyWorldScene(loop, members: 0),
        zado: _stand,
        onRefresh: controller.refresh,
        // Creating is the one primary action: docked in the thumb zone, in
        // its own strip, so it never covers a card.
        dockHeight: 88,
        overlay: PositionedDirectional(
          start: ZadSpacing.gutter,
          end: ZadSpacing.gutter,
          bottom: ZadSpacing.md,
          child: SizedBox(
            height: 56,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                shape: const StadiumBorder(),
                backgroundColor: ZadWorldColors.family,
              ),
              onPressed: widget.busy
                  ? null
                  : () => controller.create(
                      alias: _alias.text.trim().isEmpty
                          ? null
                          : _alias.text.trim(),
                    ),
              icon: const Icon(ZadIcons.add),
              label: Text(l.familyCreateButton),
            ),
          ),
        ),
        slivers: <Widget>[
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.gutter),
            sliver: SliverList.list(
              children: <Widget>[
                if (widget.requestSent)
                  ZadWorldCard(child: Text(l.familyJoinSentNotice)),
                ZadWorldCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(l.familyWelcomeTitle, style: ZadType.titleMedium),
                      const SizedBox(height: ZadSpacing.xs),
                      Text(
                        l.familyWelcomeBody,
                        style: ZadType.bodyMedium.copyWith(
                          color: ZadColors.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: ZadSpacing.md),
                ZadWorldCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(l.familyAliasCardTitle, style: ZadType.titleSmall),
                      const SizedBox(height: ZadSpacing.sm),
                      TextField(
                        controller: _alias,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: l.familyAliasLabel,
                          hintText: l.familyAliasHint,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: ZadSpacing.md),
                ZadWorldCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(l.familyJoinCardTitle, style: ZadType.titleSmall),
                      const SizedBox(height: ZadSpacing.sm),
                      TextField(
                        controller: _code,
                        textDirection: TextDirection.ltr,
                        textCapitalization: TextCapitalization.characters,
                        autocorrect: false,
                        decoration: InputDecoration(
                          labelText: l.familyCodeLabel,
                          hintText: l.familyCodeHint,
                        ),
                        onChanged: (v) {
                          final code = extractInviteCode(v);
                          if (code != v) {
                            _code.value = TextEditingValue(
                              text: code,
                              selection: TextSelection.collapsed(
                                offset: code.length,
                              ),
                            );
                          }
                          setState(() {});
                        },
                      ),
                      const SizedBox(height: ZadSpacing.md),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            shape: const StadiumBorder(),
                            foregroundColor: ZadWorldColors.family,
                          ),
                          onPressed: widget.busy || !canJoin
                              ? null
                              : () => controller.join(
                                  code: _code.text.trim(),
                                  alias: _alias.text.trim(),
                                ),
                          icon: const Icon(ZadIcons.forward),
                          label: Text(l.familyJoinButton),
                        ),
                      ),
                      const SizedBox(height: ZadSpacing.xs),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(0, 44),
                          foregroundColor: ZadWorldColors.family,
                        ),
                        onPressed: widget.busy
                            ? null
                            : () =>
                                  unawaited(showJoinFamilyDialog(context, ref)),
                        icon: const Icon(ZadIcons.joinFamily, size: 18),
                        label: Text(l.familyJoinPasteLink),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: ZadSpacing.md),
                const StaffClaimCard(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── In a family ─────────────────────────────────────────────────────────────

class _ActiveFamily extends ConsumerStatefulWidget {
  const new({
    required this.family,
    required this.view,
    required this.showFinancials,
    this.initialTab = 0,
  });

  final Family family;
  final FamilyView view;
  final bool showFinancials;
  final int initialTab;

  @override
  ConsumerState<_ActiveFamily> createState() => _ActiveFamilyState();
}

class _ActiveFamilyState extends ConsumerState<_ActiveFamily> {
  @override
  void initState() {
    super.initState();
    // A deep link to one section opens that page over the home.
    final n = widget.initialTab - 1;
    if (n >= 0 && n < FamilySection.values.length) {
      final section = FamilySection.values[n];
      if (!section.parentOnly || _isParent) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          unawaited(
            showFamilySection(
              context,
              section,
              showFinancials: widget.showFinancials,
            ),
          );
        });
      }
    }
  }

  bool get _isParent => widget.view.isAdmin && widget.showFinancials;

  /// «٣ أفراد · ٢ مهام قدامكم»: the members, then what is waiting — a
  /// parent's money requests first, else the tasks still open. `waiting` is
  /// whether there is anything after the members.
  (String, bool) _stateLine(ZadL10n l, FamilyLifeView life, int members) {
    final requests = _isParent
        ? life.messages
              .where(
                (m) =>
                    m.type == FamilyMessageType.purchaseRequest &&
                    m.requestStatus == RequestStatus.pending,
              )
              .length
        : 0;
    final chores = life.chores.where((c) => !c.isCompleted).length;
    final waiting = requests > 0 || chores > 0;
    return (
      <String>[
        l.familyMembersCount(members),
        if (requests > 0)
          l.familyWorldRequests(requests)
        else if (chores > 0)
          l.familyWorldChores(chores),
      ].join(' · '),
      waiting,
    );
  }

  Future<void> _refresh() async {
    await ref.read(familyControllerProvider.notifier).refresh();
    await ref.read(familyLifeControllerProvider.notifier).refresh();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final family = widget.family;
    final view = widget.view;
    final life = ref.watch(familyLifeControllerProvider);
    final me = family.me(view.userId);
    final owner = familyOwnerAlias(family);
    final title = owner == null ? l.familyHeaderTitle : l.familyTitleOf(owner);
    final (line, waiting) = _stateLine(l, life, family.members.length);

    // The shared-life controller's one-off messages.
    ref.listen<int>(
      familyLifeControllerProvider.select((v) => v.noticeSerial),
      (_, _) {
        final notice = ref.read(familyLifeControllerProvider).notice;
        if (notice != null) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(notice)));
        }
      },
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ZadWorldScaffold(
        world: ZadWorld.family,
        eyebrow: l.worldLabelFamily,
        title: title,
        stateLine: line,
        scene: (loop) => FamilyWorldScene(loop, members: family.members.length),
        zado: ZadWorldZado(
          left: _stand.left,
          top: _stand.top,
          size: _stand.size,
          state: waiting ? CompanionState.alert : CompanionState.happy,
        ),
        onRefresh: _refresh,
        // The emergency call sits beside the title, on the first screen.
        // Floating over the page, at either end, it covered the cards' text
        // (owner).
        headerAction: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            IconButton(
              tooltip: l.emergencyCardTitle,
              onPressed: () => unawaited(ZadScreens.showEmergencyCard(context)),
              icon: const Icon(Icons.medical_information_outlined),
              style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
            ),
            IconButton(
              tooltip: l.familyActionSos,
              onPressed: () => unawaited(confirmAndSendSos(context, ref)),
              icon: const Icon(ZadIcons.sos),
              style: IconButton.styleFrom(
                minimumSize: const Size(48, 48),
                foregroundColor: Colors.white,
                backgroundColor: ZadColors.terracottaRust,
              ),
            ),
          ],
        ),
        slivers: <Widget>[
          if (view.isAdmin && view.requests.isNotEmpty)
            const SliverToBoxAdapter(child: FamilyJoinRequestsCard()),
          if (view.isAdmin)
            const SliverToBoxAdapter(child: FamilyPersonMergeCard()),
          SliverToBoxAdapter(
            child: FamilyStories(
              family: family,
              onAdd: () => unawaited(showFamilyAddSheet(context, ref, family)),
              onOpen: (m) => unawaited(
                showMemberProfile(
                  context,
                  member: m,
                  view: view,
                  showFinancials: widget.showFinancials,
                ),
              ),
            ),
          ),
          // The adult's own question: never on a phone in a child's hand. A
          // lone admin is not asked to show themselves their own traits.
          if (widget.showFinancials &&
              !ref.watch(kidsModeActiveProvider) &&
              (!view.isAdmin ||
                  family.members.any(
                    (m) =>
                        m.role == FamilyRole.admin && m.userId != view.userId,
                  )))
            SliverToBoxAdapter(child: TraitConsentPrompt(userId: view.userId)),
          SliverToBoxAdapter(
            child: FamilyLoungeCard(
              compact: true,
              showFinancials: widget.showFinancials,
              onOpen: (s) => unawaited(
                showFamilySection(
                  context,
                  s,
                  showFinancials: widget.showFinancials,
                ),
              ),
            ),
          ),
          const SliverToBoxAdapter(child: FamilyStockCard()),
          if (me != null)
            SliverToBoxAdapter(
              child: FamilyChatCard(
                family: family,
                me: me,
                onOpen: () => unawaited(showFamilyChat(context)),
              ),
            ),
          SliverToBoxAdapter(
            child: FamilySectionTiles(
              family: family,
              isParent: _isParent,
              showFinancials: widget.showFinancials,
            ),
          ),
          // Not in kids mode: the phone is in a child's hand.
          if (widget.showFinancials)
            const SliverToBoxAdapter(child: FamilyPresenceCard()),
          SliverToBoxAdapter(
            child: FamilyCouncilCard(generalOnly: !widget.showFinancials),
          ),
          if (widget.showFinancials)
            const SliverToBoxAdapter(child: FamilyHomeLinksCard()),
          if (widget.showFinancials)
            const SliverToBoxAdapter(child: FamilyCustodyCard()),
          if (widget.showFinancials && _isParent)
            SliverToBoxAdapter(child: StaffCard(familyId: family.id)),
        ],
      ),
    );
  }
}
