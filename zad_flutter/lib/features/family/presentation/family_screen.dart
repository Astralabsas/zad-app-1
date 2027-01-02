/// «العيلة» as one quiet column (the second tab): the people as faces with
/// when they were last seen, one «ابعت رسالة», what is happening, what the
/// family needs from this person, then every other place of the family once,
/// in one grouped list. With no family: Zado and two actions, start one or
/// join with a code.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/components/zad_trailing_gap.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/family_add_sheet.dart';
import 'package:zad/features/family/presentation/family_dialogs.dart';
import 'package:zad/features/family/presentation/family_hub.dart';
import 'package:zad/features/family/presentation/family_join_requests_card.dart';
import 'package:zad/features/family/presentation/family_person_merge_card.dart';
import 'package:zad/features/family/presentation/family_sections.dart';
import 'package:zad/features/family/presentation/family_send_sheet.dart';
import 'package:zad/features/family/presentation/family_stories.dart';
import 'package:zad/features/family/presentation/member_profile_page.dart';
import 'package:zad/shared/chat/application/chat_controller.dart';
import 'package:zad/shared/family/application/family_chat_read.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_format.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/presentation/member_traits_prompt.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/navigation/zad_slots.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';
import 'package:zad/shared/staff/my_trips_card.dart';
import 'package:zad/shared/worlds/art/art.dart';
import 'package:zad/shared/worlds/presentation/page_actions.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// Opens the screen on [initialTab] — 1 المهام, 2 الأعضاء, 3 البقالة (and,
/// for a parent, 4 الأبناء, 5 الأهداف); 0 is the home itself.
Future<void> showFamilyScreen(BuildContext context, {int initialTab = 0}) =>
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => FamilyScreen(initialTab: initialTab),
      ),
    );

/// The screen.
class FamilyScreen extends ConsumerWidget {
  /// Creates the screen; [showFinancials] false is Kotlin's kids mode — no
  /// balances, goals, limits or rewards.
  const new({this.showFinancials = true, this.initialTab = 0, super.key});

  /// Whether money is shown.
  final bool showFinancials;

  /// The section opening over the home, once the family has loaded.
  final int initialTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(familyControllerProvider);

    // Every refusal says why, in words — never a silent no.
    ref.listen<FamilyFailure?>(
      familyControllerProvider.select((v) => v.failure),
      (_, failure) {
        if (failure == null) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(familyFailureMessage(failure, context.l10n))),
        );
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

/// The page's frame: the family's tint, a back arrow only when pushed, and the
/// camera and the voice docked under it ([docked]: not in the kids' shell).
class _Frame extends StatelessWidget {
  const new({
    required this.onRefresh,
    required this.children,
    this.docked = false,
  });

  final Future<void> Function() onRefresh;
  final List<Widget> children;
  final bool docked;

  @override
  Widget build(BuildContext context) {
    final page = RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        key: const PageStorageKey<String>('family'),
        padding: EdgeInsets.only(
          top: ZadSpacing.lg,
          bottom: docked ? ZadSpacing.lg : 128,
        ),
        children: children,
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            ZadWorldColors.tint(ZadWorld.family.color),
            ZadColors.canvasMid,
          ],
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          bottom: false,
          child: docked
              ? ZadDocked(actions: const ZadPageActions(), child: page)
              : page,
        ),
      ),
    );
  }
}

Widget _block(Widget child) => ZadTrailingGap(
  gap: ZadSpacing.lg,
  child: Padding(
    padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.gutter),
    child: child,
  ),
);

// ── Loading ─────────────────────────────────────────────────────────────────

class _Loading extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    return _Frame(
      onRefresh: ref.read(familyControllerProvider.notifier).refresh,
      children: <Widget>[
        _block(
          Column(
            children: <Widget>[
              const CompanionOrb(),
              const SizedBox(height: ZadSpacing.md),
              Text(
                l.familyLoadingTitle,
                textAlign: TextAlign.center,
                style: ZadType.headlineMedium,
              ),
              const SizedBox(height: ZadSpacing.xs),
              Text(
                l.familyLoadingMessage,
                textAlign: TextAlign.center,
                style: ZadType.bodyMedium.copyWith(color: ZadColors.inkMuted),
              ),
              const SizedBox(height: ZadSpacing.md),
              TextButton(
                onPressed: ref.read(familyControllerProvider.notifier).refresh,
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
    );
  }
}

// ── No family yet ───────────────────────────────────────────────────────────

class _NoFamily extends ConsumerWidget {
  const new({required this.busy, this.requestSent = false});

  final bool busy;

  /// The public code was used; an admin has not answered.
  final bool requestSent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final controller = ref.read(familyControllerProvider.notifier);
    return _Frame(
      onRefresh: controller.refresh,
      children: <Widget>[
        _block(
          Column(
            children: <Widget>[
              const CompanionOrb(size: 120),
              const SizedBox(height: ZadSpacing.lg),
              Text(
                l.familyWelcomeTitle,
                textAlign: TextAlign.center,
                style: ZadType.headlineMedium,
              ),
              const SizedBox(height: ZadSpacing.xs),
              Text(
                l.familyWelcomeBody,
                textAlign: TextAlign.center,
                style: ZadType.bodyMedium.copyWith(color: ZadColors.inkMuted),
              ),
              if (requestSent) ...<Widget>[
                const SizedBox(height: ZadSpacing.md),
                Text(
                  l.familyJoinSentNotice,
                  textAlign: TextAlign.center,
                  style: ZadType.bodyMedium.copyWith(
                    color: ZadWorldColors.family,
                  ),
                ),
              ],
              const SizedBox(height: ZadSpacing.xl),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: FilledButton(
                  key: const ValueKey<String>('family-start'),
                  style: FilledButton.styleFrom(
                    shape: const StadiumBorder(),
                    backgroundColor: ZadWorldColors.family,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: busy ? null : controller.create,
                  child: Text(l.familyNoneInvite, textAlign: TextAlign.center),
                ),
              ),
              const SizedBox(height: ZadSpacing.sm),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: OutlinedButton(
                  key: const ValueKey<String>('family-join'),
                  style: OutlinedButton.styleFrom(
                    shape: const StadiumBorder(),
                    foregroundColor: ZadWorldColors.family,
                  ),
                  onPressed: busy
                      ? null
                      : () => unawaited(showJoinFamilyDialog(context, ref)),
                  child: Text(l.familyNoneJoin, textAlign: TextAlign.center),
                ),
              ),
            ],
          ),
        ),
        _block(const StaffClaimCard()),
      ],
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
    final me = widget.family.me(widget.view.userId);
    // A deep link to one section opens that page over the home; a chat seen
    // for the first time starts with nothing unread.
    final n = widget.initialTab - 1;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (me != null) {
        unawaited(
          ref
              .read(familyChatReadProvider.notifier)
              .ensureBaseline(me.id, widget.family.id),
        );
      }
      if (n >= 0 && n < FamilySection.values.length) {
        final section = FamilySection.values[n];
        if (!section.parentOnly || _isParent) {
          unawaited(
            showFamilySection(
              context,
              section,
              showFinancials: widget.showFinancials,
            ),
          );
        }
      }
    });
  }

  bool get _isParent => widget.view.isAdmin && widget.showFinancials;

  Future<void> _refresh() async {
    await ref.read(familyControllerProvider.notifier).refresh();
    await ref.read(familyLifeControllerProvider.notifier).refresh();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final family = widget.family;
    final view = widget.view;
    final me = family.me(view.userId);
    final isChildOrKids =
        me?.role == FamilyRole.child ||
        ref.watch(isChildRoleProvider) ||
        ref.watch(kidsModeActiveProvider);
    final owner = familyOwnerAlias(family);
    final title = owner == null ? l.familyHeaderTitle : l.familyTitleOf(owner);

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

    return _Frame(
      docked: widget.showFinancials,
      onRefresh: _refresh,
      children: <Widget>[
        _block(
          Row(
            children: <Widget>[
              if (Navigator.of(context).canPop())
                IconButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  tooltip: l.worldBack,
                  icon: const Icon(Icons.arrow_back_ios_new_rounded),
                ),
              const CompanionOrb(size: 56),
              const SizedBox(width: ZadSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: ZadType.headlineMedium,
                    ),
                    Text(
                      l.familyMembersCount(family.members.length),
                      style: ZadType.bodyMedium.copyWith(
                        color: ZadColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              // The emergency call stays one tap away, on the first screen.
              IconButton(
                tooltip: l.emergencyCardTitle,
                onPressed: () =>
                    unawaited(ZadScreens.showEmergencyCard(context)),
                icon: ZadArt.icon(ZadIconArt.idcard, size: 28),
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
        ),
        ZadTrailingGap(
          gap: ZadSpacing.md,
          child: FamilyStories(
            family: family,
            onAdd: isChildOrKids
                ? null
                : () => unawaited(showFamilyAddSheet(context, ref, family)),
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
        if (me != null)
          _block(
            SizedBox(
              height: 56,
              child: FilledButton.icon(
                key: const ValueKey<String>('family-send'),
                style: FilledButton.styleFrom(
                  shape: const StadiumBorder(),
                  backgroundColor: ZadWorldColors.family,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => unawaited(
                  showFamilySendSheet(context, family: family, me: me),
                ),
                icon: const Icon(Icons.send_rounded),
                label: Text(l.familySendTitle),
              ),
            ),
          ),
        // A tracked request, not a chat line: Zad picks who, and it comes
        // back as a card to accept, buy and approve.
        if (me != null && !ref.watch(kidsModeActiveProvider))
          _block(
            SizedBox(
              height: 52,
              child: OutlinedButton.icon(
                key: const ValueKey<String>('family-ask-someone'),
                onPressed: () {
                  ref
                      .read(chatPrefillProvider.notifier)
                      .offer(l.familyAskStarter);
                  Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(
                      builder: (_) => ZadSlots.chatScreen(),
                    ),
                  );
                },
                icon: const Icon(Icons.shopping_basket_outlined),
                label: Text(l.familyAskSomeone),
              ),
            ),
          ),
        // Who was asked for what, and the answers waiting on this member.
        if (me != null && !isChildOrKids) _block(ZadSlots.errandInboxBlock()),
        _block(
          FamilyActivity(family: family, showFinancials: widget.showFinancials),
        ),
        // An admin's decisions and the adult's own question: each draws
        // nothing when it has nothing. Never on a phone in a child's hand
        // (the trait question), and a lone admin is not asked to show
        // themselves their own traits.
        if (view.isAdmin && view.requests.isNotEmpty)
          const ZadTrailingGap(
            gap: ZadSpacing.lg,
            child: FamilyJoinRequestsCard(),
          ),
        if (view.isAdmin)
          const ZadTrailingGap(
            gap: ZadSpacing.lg,
            child: FamilyPersonMergeCard(),
          ),
        if (widget.showFinancials &&
            !ref.watch(kidsModeActiveProvider) &&
            (!view.isAdmin ||
                family.members.any(
                  (m) => m.role == FamilyRole.admin && m.userId != view.userId,
                )))
          ZadTrailingGap(
            gap: ZadSpacing.lg,
            child: TraitConsentPrompt(userId: view.userId),
          ),
        _block(
          FamilyNeeds(
            isParent: _isParent,
            showFinancials: widget.showFinancials,
          ),
        ),
        _block(
          FamilyPlaces(
            family: family,
            me: me,
            isParent: _isParent,
            showFinancials: widget.showFinancials,
          ),
        ),
      ],
    );
  }
}
