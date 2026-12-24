/// "زاد عارف عني إيه": what the brain carries into every conversation about
/// this customer, shown to them — who they are, what their habits look like,
/// and every note it keeps — with a way to correct the first and forget the
/// rest.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat, NumberFormat;
import 'package:timezone/timezone.dart' as tz;
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_art_loading.dart';
import 'package:zad/core/design/components/zad_card.dart';
import 'package:zad/core/design/components/zad_empty_state.dart';
import 'package:zad/core/design/components/zad_hero_dialog.dart';
import 'package:zad/core/design/components/zad_sheet_hero.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/brain/data/staples_remote.dart';
import 'package:zad/features/brain/presentation/item_preferences_card.dart';
import 'package:zad/features/brain/presentation/profile_sheet.dart';
import 'package:zad/shared/ads/presentation/ad_slots.dart';
import 'package:zad/shared/brain/application/memory_controller.dart';
import 'package:zad/shared/brain/domain/customer_profile.dart';
import 'package:zad/shared/brain/domain/habits.dart';
import 'package:zad/shared/brain/domain/memory_note.dart';
import 'package:zad/shared/brain/presentation/household_people_card.dart';
import 'package:zad/shared/family/data/member_traits_remote.dart';
import 'package:zad/shared/family/presentation/member_tastes_card.dart';
import 'package:zad/shared/family/presentation/member_traits_card.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/market/domain/market.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';
import 'package:zad/shared/worlds/world_group.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// Opens the screen.
Future<void> showMemoryScreen(BuildContext context) => Navigator.of(context)
    .push<void>(MaterialPageRoute<void>(builder: (_) => const MemoryScreen()));

String _money(double amount) => NumberFormat('#,##0.##', 'en').format(amount);

/// The screen.
class MemoryScreen extends ConsumerStatefulWidget {
  /// Creates the screen.
  const new({super.key});

  @override
  ConsumerState<MemoryScreen> createState() => _MemoryScreenState();
}

class _MemoryScreenState extends ConsumerState<MemoryScreen> {
  @override
  void initState() {
    super.initState();
    // After this frame: a refresh changes provider state, which is not
    // allowed while the tree is building.
    unawaited(
      Future<void>.microtask(
        () => mounted
            ? ref.read(memoryControllerProvider.notifier).refresh()
            : null,
      ),
    );
  }

  void _say(String message, {SnackBarAction? action}) =>
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(message),
            action: action,
            // With an action it would otherwise stay until tapped.
            persist: false,
          ),
        );

  Future<bool> _confirm({
    required String title,
    required String body,
    required String yes,
    required ZadIconArt art,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (dialogContext) => ZadHeroDialog(
          art: ZadArt.icon(art, size: 64),
          scrollable: true,
          title: Text(title),
          content: Text(body),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(context.l10n.memWait),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(
                yes,
                style: TextStyle(color: ZadColors.terracottaRust),
              ),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _forget(MemoryNote note) async {
    final yes = await _confirm(
      title: context.l10n.memForgetTitle,
      body: context.l10n.memForgetBody,
      yes: context.l10n.memForgetYes,
      art: ZadIconArt.trash,
    );
    if (!yes || !mounted) return;
    final failure = await ref
        .read(memoryControllerProvider.notifier)
        .forget(note);
    if (mounted) {
      _say(failure?.message(context.l10n) ?? context.l10n.memForgotten);
    }
  }

  Future<void> _correct(MemoryNote note) async {
    final typed = await showDialog<String>(
      context: context,
      builder: (_) => _CorrectDialog(initial: note.note),
    );
    if (typed == null || typed.length < 2 || typed == note.note || !mounted) {
      return;
    }
    final failure = await ref
        .read(memoryControllerProvider.notifier)
        .correct(note, typed);
    if (mounted) {
      _say(failure?.message(context.l10n) ?? context.l10n.memCorrected);
    }
  }

  Future<void> _freeze(MemoryNote note) async {
    final failure = await ref
        .read(memoryControllerProvider.notifier)
        .setFrozen(note, frozen: !note.frozen);
    if (!mounted) return;
    _say(
      failure?.message(context.l10n) ??
          (note.frozen
              ? context.l10n.memUnfrozenDone
              : context.l10n.memFrozenDone),
    );
  }

  Future<void> _clearOutings() async {
    final yes = await _confirm(
      title: context.l10n.memClearTitle,
      body: context.l10n.memClearBody,
      yes: context.l10n.memClearYes,
      art: ZadIconArt.pin,
    );
    if (!yes || !mounted) return;
    final failure = await ref
        .read(memoryControllerProvider.notifier)
        .clearOutings();
    if (mounted) {
      _say(failure?.message(context.l10n) ?? context.l10n.memCleared);
    }
  }

  /// "Right" or "wrong" on a staple or another trait; [wrongBody] is what
  /// "wrong" asks before it hides it.
  Future<void> _judge(
    String id, {
    required bool right,
    required String wrongBody,
  }) async {
    final l = context.l10n;
    final remote = ref.read(staplesRemoteProvider);
    if (!right) {
      final yes = await _confirm(
        title: l.staplesWrongTitle,
        body: wrongBody,
        yes: l.staplesWrongYes,
        art: ZadIconArt.trash,
      );
      if (!yes || !mounted) return;
    }
    var saved = true;
    try {
      await remote.judge(id, right: right);
    } on Object catch (error) {
      debugPrint('staple verdict not saved: $error');
      saved = false;
    }
    if (!mounted) return;
    if (saved) _rereadStaples();
    if (!saved) {
      _say(l.staplesNotSaved);
    } else if (right) {
      _say(l.staplesRightSaid);
    } else {
      _say(
        l.staplesWrongSaid,
        action: SnackBarAction(
          label: l.staplesUndo,
          // Undo still counts after the page is left.
          onPressed: () => unawaited(
            mounted ? _restore(id) : remote.restore(id).catchError((_) {}),
          ),
        ),
      );
    }
  }

  /// Takes a "wrong" back, from the snackbar or the muted list.
  Future<void> _restore(String id) async {
    final l = context.l10n;
    var saved = true;
    try {
      await ref.read(staplesRemoteProvider).restore(id);
    } on Object catch (error) {
      debugPrint('staple not restored: $error');
      saved = false;
    }
    if (!mounted) return;
    if (saved) _rereadStaples();
    _say(saved ? l.staplesRestored : l.staplesNotSaved);
  }

  void _rereadStaples() => ref
    ..invalidate(staplesProvider)
    ..invalidate(mutedStaplesProvider)
    ..invalidate(twinTraitsProvider)
    ..invalidate(mutedTwinTraitsProvider)
    ..invalidate(memberTraitsProvider(null));

  Future<void> _editProfile(CustomerProfile? current) async {
    final edited = await showProfileSheet(context, current);
    if (edited == null || !mounted) return;
    final failure = await ref
        .read(memoryControllerProvider.notifier)
        .saveProfile(edited);
    if (mounted) _say(failure?.message(context.l10n) ?? context.l10n.memSaved);
  }

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(memoryControllerProvider);
    final snapshot = view.snapshot;
    // A temporary note past its day stays in the cache until the next refresh;
    // it is no longer something زاد knows.
    final now = ref.read(nowProvider)();
    final notes = <MemoryNote>[
      for (final n in snapshot.notes)
        if (n.isLiveAt(now)) n,
    ];
    final zone = tz.getLocation(ref.watch(accountTimeZoneProvider));
    // Before the first answer an empty snapshot is "not read yet".
    final loading = !view.hasFetched && view.isRefreshing && notes.isEmpty;

    return DecoratedBox(
      decoration: BoxDecoration(gradient: ZadColors.canvas),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: Text(context.l10n.memTitle)),
        body: RefreshIndicator(
          onRefresh: () {
            _rereadStaples();
            return ref.read(memoryControllerProvider.notifier).refresh();
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(ZadSpacing.gutter),
            children: <Widget>[
              Center(
                child: ZadSheetHero(
                  art: ZadArt.icon(ZadIconArt.brain, size: 64),
                ),
              ),
              const SizedBox(height: ZadSpacing.md),
              if (view.error != null) ...<Widget>[
                _Banner(context.l10n.memStale),
                const SizedBox(height: ZadSpacing.md),
              ],
              const _BrainDoors(),
              _ProfileCard(
                profile: snapshot.profile,
                saving: view.savingProfile,
                onEdit: () => _editProfile(snapshot.profile),
              ),
              const SizedBox(height: ZadSpacing.md),
              const HouseholdPeopleCard(),
              _HabitsCard(
                habits: snapshot.habits,
                currency: currencyLabel(
                  view.currency ?? '',
                  arabic: context.l10n.localeName.startsWith('ar'),
                ),
                clearing: view.clearingOutings,
                onClearOutings: _clearOutings,
              ),
              const SizedBox(height: ZadSpacing.md),
              _StaplesCard(
                staples: ref.watch(staplesProvider),
                muted: ref.watch(mutedStaplesProvider),
                zone: zone,
                onJudge: (s, {required right}) => _judge(
                  s.id,
                  right: right,
                  wrongBody: context.l10n.staplesWrongBody(s.item),
                ),
                onRestore: _restore,
              ),
              const SizedBox(height: ZadSpacing.md),
              _TraitsCard(
                traits: ref.watch(twinTraitsProvider),
                muted: ref.watch(mutedTwinTraitsProvider),
                currency: currencyLabel(
                  view.currency ?? '',
                  arabic: context.l10n.localeName.startsWith('ar'),
                ),
                zone: zone,
                onJudge: (t, {required right}) => _judge(
                  t.id,
                  right: right,
                  wrongBody: context.l10n.twinWrongBody,
                ),
                onRestore: _restore,
              ),
              const SizedBox(height: ZadSpacing.md),
              const ItemPreferencesCard(),
              const SizedBox(height: ZadSpacing.xl),
              Padding(
                padding: const EdgeInsets.only(
                  right: ZadSpacing.xs,
                  bottom: ZadSpacing.sm,
                ),
                child: Text(
                  context.l10n.memRemembers,
                  style: ZadType.labelLarge.copyWith(color: ZadColors.inkMuted),
                ),
              ),
              if (loading)
                ZadArtLoading(art: ZadArt.icon(ZadIconArt.folder, size: 64))
              // Never read and nothing cached: that is not «no memories».
              else if (notes.isEmpty && !view.hasFetched && view.error != null)
                ZadEmptyState(
                  icon: ZadIcons.failed,
                  art: ZadArt.icon(ZadIconArt.wrench, size: 64),
                  title: context.l10n.loadFailedTitle,
                  message: context.l10n.loadFailedBody,
                  tone: ZadEmptyTone.problem,
                  action: FilledButton(
                    onPressed: () => unawaited(
                      ref.read(memoryControllerProvider.notifier).refresh(),
                    ),
                    child: Text(context.l10n.commonRetry),
                  ),
                )
              else if (notes.isEmpty)
                ZadEmptyState(
                  icon: ZadIcons.memory,
                  art: ZadArt.icon(ZadIconArt.seed, size: 64),
                  title: context.l10n.memNoneTitle,
                  message: context.l10n.memNoneBody,
                )
              else
                for (final note in notes) ...<Widget>[
                  _NoteCard(
                    note: note,
                    lastDay: lastDayLabel(note.validUntil, zone, context.l10n),
                    forgetting: view.forgettingId == note.id,
                    onForget: view.forgettingId == null
                        ? () => _forget(note)
                        : null,
                    onCorrect: () => _correct(note),
                    onFreeze: () => _freeze(note),
                  ),
                  const SizedBox(height: ZadSpacing.sm),
                ],
              // The account's own traits: reachable without a family too.
              const SizedBox(height: ZadSpacing.md),
              const ZadCard(child: MemberTraitsCard(memberId: null)),
              MemberTastesCard(
                memberId: null,
                wrap: (child) => Padding(
                  padding: const EdgeInsets.only(top: ZadSpacing.md),
                  child: ZadCard(child: child),
                ),
              ),
              const ZadPageEndAd(),
              const SizedBox(height: ZadSpacing.xxl),
            ],
          ),
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: ZadColors.mustardOchre.withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(ZadSpacing.md),
    ),
    child: Padding(
      padding: const EdgeInsets.all(ZadSpacing.md),
      child: Row(
        children: <Widget>[
          ZadArt.icon(ZadIconArt.bell, size: 32),
          const SizedBox(width: ZadSpacing.sm),
          Expanded(
            child: Text(
              text,
              style: ZadType.bodySmall.copyWith(color: ZadColors.slate),
            ),
          ),
        ],
      ),
    ),
  );
}

/// A label and its value, side by side.
class _Line extends StatelessWidget {
  const new(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: ZadSpacing.xs),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
          ),
        ),
        const SizedBox(width: ZadSpacing.md),
        Expanded(flex: 3, child: Text(value, style: ZadType.bodyMedium)),
      ],
    ),
  );
}

class _CardHeader extends StatelessWidget {
  const new({
    required this.art,
    required this.title,
    required this.subtitle,
    this.action,
  });

  final ZadIconArt art;
  final String title;
  final String subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      SizedBox(
        width: double.infinity,
        child: OverflowBar(
          alignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                ZadArt.icon(art, size: 32),
                const SizedBox(width: ZadSpacing.sm),
                Flexible(child: Text(title, style: ZadType.titleSmall)),
              ],
            ),
            ?action,
          ],
        ),
      ),
      const SizedBox(height: ZadSpacing.xs),
      Text(
        subtitle,
        style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
      ),
    ],
  );
}

/// What else زاد knows about this home, each on its own page.
class _BrainDoors extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    Widget row(String title, String subtitle, OpenScreen open) =>
        ZadWorldMenuRow(
          art: ZadIconArt.brain,
          color: ZadWorld.brain.color,
          title: title,
          subtitle: subtitle,
          onTap: () => unawaited(open(context)),
        );
    return ZadWorldGroup(
      children: <Widget>[
        row(
          l.brainCardMapTitle,
          l.brainCardMapBody,
          ZadScreens.showKnowledgeMap,
        ),
        row(l.learnedTitle, l.learnedSettingsBody, ZadScreens.showWhatILearned),
        row(
          l.bhTitle,
          l.settingsBrainHealthSubtitle,
          ZadScreens.showBrainHealth,
        ),
      ],
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const new({
    required this.profile,
    required this.saving,
    required this.onEdit,
  });

  final CustomerProfile? profile;
  final bool saving;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final unknown = l.memUnknown;
    final p = profile ?? const CustomerProfile();
    final household = <String>[
      if (p.householdSize case final int n) l.memPeople(n),
      if (p.kidsCount case final int n) l.memKids(n),
    ].join(' · ');
    final pay = switch (p.payDay) {
      final int day => <String>[
        l.memPayDay(day),
        if (p.payFrequency case final String f) ProfileLabels.frequency(f, l),
      ].join(' · '),
      null => unknown,
    };

    return ZadCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _CardHeader(
            art: ZadIconArt.person,
            title: l.memWho,
            subtitle: l.memWhoSub,
            action: FilledButton.tonalIcon(
              onPressed: saving ? null : onEdit,
              style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
              icon: saving
                  ? const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(ZadIcons.edit, size: 16),
              label: Text(l.memEdit),
            ),
          ),
          const SizedBox(height: ZadSpacing.md),
          _Line(l.memLineName, p.preferredName ?? unknown),
          _Line(
            l.memLineGender,
            p.gender.labelled((v) => ProfileLabels.gender(v, l)) ?? unknown,
          ),
          _Line(
            l.memLineRole,
            p.householdRole.labelled((v) => ProfileLabels.role(v, l)) ??
                unknown,
          ),
          _Line(
            l.memLineAge,
            p.ageRange.labelled((v) => ProfileLabels.age(v, l)) ?? unknown,
          ),
          _Line(l.memLineJob, p.occupation ?? unknown),
          _Line(l.memLinePay, pay),
          _Line(l.memLineHome, household.isEmpty ? unknown : household),
          _Line(l.memLineCity, p.city ?? unknown),
          _Line(
            l.memLineDialect,
            p.dialect.labelled((v) => ProfileLabels.dialect(v, l)) ??
                l.memDialectDefault,
          ),
          _Line(
            l.memLineVoice,
            ProfileLabels.zadVoice(p.zadVoice ?? 'female', l),
          ),
        ],
      ),
    );
  }
}

extension on String? {
  String? labelled(String Function(String) f) => switch (this) {
    final String v => f(v),
    null => null,
  };
}

class _HabitsCard extends StatelessWidget {
  const new({
    required this.habits,
    required this.currency,
    required this.clearing,
    required this.onClearOutings,
  });

  final HabitsSummary habits;
  final String? currency;
  final bool clearing;
  final VoidCallback onClearOutings;

  String _amount(double v) => '${_money(v)} ${currency ?? ''}'.trim();

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return ZadCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _CardHeader(
            art: ZadIconArt.chart,
            title: l.memHabitsTitle,
            subtitle: l.memHabitsSub,
          ),
          const SizedBox(height: ZadSpacing.md),
          if (habits.isEmpty)
            Text(
              l.memHabitsLearning,
              style: ZadType.bodyMedium.copyWith(color: ZadColors.inkMuted),
            )
          else ...<Widget>[
            if (habits.avgWeeklySpending case final double v)
              _Line(l.memHabitWeekly, _amount(v)),
            if (habits.topCategories.isNotEmpty)
              _Line(l.memHabitTopCats, habits.topCategories.join(l.memListSep)),
            if (habits.busiestWeekday case final String day)
              _Line(l.memHabitBusyDay, day),
            if (habits.subscriptionsMonthly case final double v)
              _Line(l.memHabitSubs, _amount(v)),
            if (habits.outingsCount > 0) ...<Widget>[
              _Line(
                l.memHabitOutings30,
                l.memOutingsCount(habits.outingsCount),
              ),
              if (habits.avgSpendPerOuting case final double v)
                _Line(l.memHabitPerOuting, _amount(v)),
              if (habits.topPlaces.isNotEmpty)
                _Line(l.memHabitPlaces, habits.topPlaces.join(l.memListSep)),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: clearing ? null : onClearOutings,
                  style: TextButton.styleFrom(
                    foregroundColor: ZadColors.terracottaRust,
                    minimumSize: const Size(0, 44),
                  ),
                  child: Text(l.memClearOutings),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// E33-1: what the server derived about the household's staples, each with
/// why, and the customer's "right" or "wrong".
class _StaplesCard extends StatelessWidget {
  const new({
    required this.staples,
    required this.muted,
    required this.zone,
    required this.onJudge,
    required this.onRestore,
  });

  final AsyncValue<List<Staple>> staples;
  final AsyncValue<List<MutedStaple>> muted;
  final tz.Location zone;
  final Future<void> Function(Staple staple, {required bool right}) onJudge;
  final Future<void> Function(String id) onRestore;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final quiet = ZadType.bodySmall.copyWith(color: ZadColors.inkMuted);
    return ZadCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _CardHeader(
            art: ZadIconArt.seed,
            title: l.staplesTitle,
            subtitle: l.staplesBody,
          ),
          const SizedBox(height: ZadSpacing.md),
          ...switch (staples) {
            AsyncValue(hasError: true) => <Widget>[
              Text(l.staplesFailed, style: quiet),
            ],
            AsyncValue(value: final List<Staple> list) when list.isEmpty =>
              <Widget>[Text(l.staplesEmpty, style: quiet)],
            AsyncValue(value: final List<Staple> list) => <Widget>[
              for (final s in list) ...<Widget>[
                Text(
                  l.staplesLine(s.item, s.cycleDays),
                  style: ZadType.bodyMedium,
                ),
                const SizedBox(height: ZadSpacing.xs),
                Text(
                  l.staplesWhy(
                    s.evidenceDays,
                    s.windowDays,
                    DateFormat(
                      'd MMMM',
                      context.dateLocale,
                    ).format(s.lastBought),
                  ),
                  style: quiet,
                ),
                _Verdict(
                  confirmed: s.confirmed,
                  onJudge: ({required right}) =>
                      unawaited(onJudge(s, right: right)),
                ),
              ],
            ],
            _ => const <Widget>[LinearProgressIndicator()],
          },
          if (muted.hasError && !staples.hasError)
            Text(l.staplesFailed, style: quiet),
          if (muted.value case final List<MutedStaple> list
              when list.isNotEmpty) ...<Widget>[
            const SizedBox(height: ZadSpacing.md),
            Text(l.staplesMutedTitle, style: ZadType.labelLarge),
            for (final m in list)
              _MutedRow(
                label: m.item,
                until: m.until,
                zone: zone,
                onRestore: () => unawaited(onRestore(m.id)),
              ),
          ],
        ],
      ),
    );
  }
}

/// "Right" and "wrong" under one finding.
class _Verdict extends StatelessWidget {
  const new({required this.confirmed, required this.onJudge});

  final bool confirmed;
  final void Function({required bool right}) onJudge;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Wrap(
      spacing: ZadSpacing.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        if (confirmed)
          Text(
            l.staplesConfirmed,
            style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
          )
        else
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
            onPressed: () => onJudge(right: true),
            child: Text(l.staplesRight),
          ),
        TextButton(
          style: TextButton.styleFrom(
            minimumSize: const Size(44, 44),
            foregroundColor: ZadColors.terracottaRust,
          ),
          onPressed: () => onJudge(right: false),
          child: Text(l.staplesWrong),
        ),
      ],
    );
  }
}

/// One muted finding, with when it may return and "bring back".
class _MutedRow extends StatelessWidget {
  const new({
    required this.label,
    required this.until,
    required this.zone,
    required this.onRestore,
  });

  final String label;
  final DateTime until;
  final tz.Location zone;
  final VoidCallback onRestore;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            l.staplesMutedLine(
              label,
              DateFormat(
                'd MMMM',
                context.dateLocale,
              ).format(tz.TZDateTime.from(until.toUtc(), zone)),
            ),
            style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
          ),
        ),
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
          onPressed: onRestore,
          child: Text(l.staplesRestore),
        ),
      ],
    );
  }
}

/// E33-2: the other things the server derived, each with why, and the same
/// "right" or "wrong" as the staples.
class _TraitsCard extends StatelessWidget {
  const new({
    required this.traits,
    required this.muted,
    required this.currency,
    required this.zone,
    required this.onJudge,
    required this.onRestore,
  });

  final AsyncValue<List<TwinTrait>> traits;
  final AsyncValue<List<MutedTrait>> muted;
  final String? currency;
  final tz.Location zone;
  final Future<void> Function(TwinTrait trait, {required bool right}) onJudge;
  final Future<void> Function(String id) onRestore;

  /// What was found, in a sentence.
  String _line(BuildContext context, String kind, Map<String, dynamic> v) {
    final l = context.l10n;
    return switch (kind) {
      'consumption' => l.twinConsumption(
        v['item'] as String,
        '${_money((v['per_week'] as num).toDouble())} '
                '${v['unit'] ?? ''}'
            .trim(),
      ),
      'weekly_rhythm' => l.twinWeekly(_weekday(context, v)),
      'season_rhythm' => l.twinSeason(
        v['season'] as String,
        (v['extra_pct'] as num).toInt(),
      ),
      'commitment' => l.twinCommitment(
        v['name'] as String,
        '${_money((v['amount'] as num).toDouble())} ${currency ?? ''}'.trim(),
      ),
      'spend_pattern' => switch (v['type']) {
        'store' => l.twinSpendStore(
          v['name'] as String,
          (v['share_pct'] as num).toInt(),
        ),
        'small' => l.twinSpendSmall(
          v['name'] as String,
          '${_money((v['per_month'] as num).toDouble())} ${currency ?? ''}'
              .trim(),
        ),
        _ => l.twinSpendDay(
          _weekday(context, v),
          (v['share_pct'] as num).toInt(),
        ),
      },
      'context_rhythm' => switch (v['pair']) {
        'rain' => l.twinContextRain(
          v['higher'] as String,
          (v['gap_pct'] as num).toInt(),
        ),
        _ => l.twinContextWeekend(
          v['higher'] as String,
          (v['gap_pct'] as num).toInt(),
        ),
      },
      _ => l.twinTransport(
        v['mode'] as String,
        (v['per_month'] as num).toInt(),
      ),
    };
  }

  // 7 January 2024 was a Sunday, the server's weekday 0.
  String _weekday(BuildContext context, Map<String, dynamic> v) => DateFormat(
    'EEEE',
    context.dateLocale,
  ).format(DateTime(2024, 1, 7 + (v['weekday'] as num).toInt()));

  String _why(BuildContext context, TwinTrait t) {
    final l = context.l10n;
    final evidence = switch (t.kind) {
      'consumption' when t.value['from'] == 'use' => l.twinEvidenceUse(
        t.evidence,
      ),
      'consumption' => l.twinEvidenceRepurchase(t.evidence),
      'weekly_rhythm' => l.twinEvidenceWeekly(
        t.evidence,
        (t.value['days_total'] as num).toInt(),
      ),
      'season_rhythm' => l.twinEvidenceSeason(t.evidence),
      'commitment' => l.twinEvidenceCommitment(t.evidence),
      'spend_pattern' => l.twinEvidenceSpend(t.evidence),
      'context_rhythm' => l.twinEvidenceContext(t.evidence),
      _ => l.twinEvidenceTransport(t.evidence),
    };
    return l.twinWhy(
      evidence,
      t.windowDays,
      DateFormat(
        t.kind == 'season_rhythm' ? 'MMMM y' : 'd MMMM',
        context.dateLocale,
      ).format(t.lastSeen),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final quiet = ZadType.bodySmall.copyWith(color: ZadColors.inkMuted);
    return ZadCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _CardHeader(
            art: ZadIconArt.chart,
            title: l.twinTitle,
            subtitle: l.twinBody,
          ),
          const SizedBox(height: ZadSpacing.md),
          ...switch (traits) {
            AsyncValue(hasError: true) => <Widget>[
              Text(l.staplesFailed, style: quiet),
            ],
            AsyncValue(value: final List<TwinTrait> list) when list.isEmpty =>
              <Widget>[Text(l.twinEmpty, style: quiet)],
            AsyncValue(value: final List<TwinTrait> list) => <Widget>[
              for (final t in list) ...<Widget>[
                Text(
                  _line(context, t.kind, t.value),
                  style: ZadType.bodyMedium,
                ),
                const SizedBox(height: ZadSpacing.xs),
                Text(_why(context, t), style: quiet),
                _Verdict(
                  confirmed: t.confirmed,
                  onJudge: ({required right}) =>
                      unawaited(onJudge(t, right: right)),
                ),
              ],
            ],
            _ => const <Widget>[LinearProgressIndicator()],
          },
          if (muted.hasError && !traits.hasError)
            Text(l.staplesFailed, style: quiet),
          if (muted.value case final List<MutedTrait> list
              when list.isNotEmpty) ...<Widget>[
            const SizedBox(height: ZadSpacing.md),
            Text(l.staplesMutedTitle, style: ZadType.labelLarge),
            for (final m in list)
              _MutedRow(
                label: _line(context, m.kind, m.value),
                until: m.until,
                zone: zone,
                onRestore: () => unawaited(onRestore(m.id)),
              ),
          ],
        ],
      ),
    );
  }
}

/// «لحد ٩ أكتوبر» for a temporary note: the last day it holds, in the
/// account's zone. [until] is the first instant it no longer does — midnight
/// after that day — so a second earlier is the day itself.
String? lastDayLabel(DateTime? until, tz.Location zone, [ZadL10n? l]) {
  final t = l ?? zadL10nArabic;
  if (until == null) return null;
  final last = tz.TZDateTime.from(
    until.toUtc().subtract(const Duration(seconds: 1)),
    zone,
  );
  return t.memUntil(DateFormat('d MMMM', t.localeName).format(last));
}

/// Owns the text controller, so it outlives the dialog's closing animation.
class _CorrectDialog extends StatefulWidget {
  const new({required this.initial});

  final String initial;

  @override
  State<_CorrectDialog> createState() => _CorrectDialogState();
}

class _CorrectDialogState extends State<_CorrectDialog> {
  late final TextEditingController _text = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AlertDialog(
      title: Text(l.memCorrectTitle),
      content: TextField(
        controller: _text,
        autofocus: true,
        maxLength: 400,
        minLines: 1,
        maxLines: 4,
        decoration: InputDecoration(hintText: l.memCorrectHint),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.commonCancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_text.text.trim()),
          child: Text(l.commonSave),
        ),
      ],
    );
  }
}

String _day(BuildContext context, DateTime at) =>
    DateFormat('d MMMM yyyy', context.l10n.localeName).format(at.toLocal());

class _NoteCard extends StatelessWidget {
  const new({
    required this.note,
    required this.lastDay,
    required this.forgetting,
    required this.onForget,
    required this.onCorrect,
    required this.onFreeze,
  });

  final VoidCallback onCorrect;
  final VoidCallback onFreeze;
  final MemoryNote note;
  final String? lastDay;
  final bool forgetting;
  final VoidCallback? onForget;

  @override
  Widget build(BuildContext context) => ZadCard(
    // The app reads right to left: the text side (right) keeps the card's
    // margin, the forget button's side (left) gives it up to the button's own
    // 48dp target.
    padding: const EdgeInsets.fromLTRB(
      ZadSpacing.xs,
      ZadSpacing.md,
      ZadSpacing.lg,
      ZadSpacing.md,
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(note.note, style: ZadType.bodyMedium),
              const SizedBox(height: ZadSpacing.sm),
              Wrap(
                spacing: ZadSpacing.sm,
                runSpacing: ZadSpacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: ZadColors.green600.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(ZadSpacing.lg),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: ZadSpacing.sm + 2,
                        vertical: 2,
                      ),
                      child: Text(
                        memoryScopeLabel(context.l10n, note.scope),
                        style: ZadType.labelSmall.copyWith(
                          color: ZadColors.green700,
                        ),
                      ),
                    ),
                  ),
                  if (note.evidenceCount > 1)
                    Text(
                      context.l10n.memConfirmedTimes(note.evidenceCount),
                      style: ZadType.labelSmall.copyWith(
                        color: ZadColors.inkMuted,
                      ),
                    ),
                  if (lastDay case final day?)
                    Text(
                      day,
                      style: ZadType.labelSmall.copyWith(
                        color: ZadColors.inkMuted,
                      ),
                    ),
                  if (note.about.isNotEmpty)
                    Text(
                      context.l10n.memAbout(
                        note.about.join(context.l10n.memListSep),
                      ),
                      style: ZadType.labelSmall.copyWith(
                        color: ZadColors.inkMuted,
                      ),
                    ),
                  if (note.frozen)
                    Text(
                      context.l10n.memFrozenTag,
                      style: ZadType.labelSmall.copyWith(
                        color: ZadColors.green700,
                      ),
                    ),
                  if (note.since case final since?)
                    Text(
                      context.l10n.memSince(_day(context, since)),
                      style: ZadType.labelSmall.copyWith(
                        color: ZadColors.inkMuted,
                      ),
                    ),
                  if (note.changedAt case final changed?)
                    Text(
                      context.l10n.memChanged(_day(context, changed)),
                      style: ZadType.labelSmall.copyWith(
                        color: ZadColors.inkMuted,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: onCorrect,
          tooltip: context.l10n.memCorrectThis,
          icon: const Icon(ZadIcons.edit, size: 18),
        ),
        IconButton(
          onPressed: onFreeze,
          tooltip: note.frozen
              ? context.l10n.memUnfreezeThis
              : context.l10n.memFreezeThis,
          icon: Icon(
            ZadIcons.pin,
            size: 18,
            color: note.frozen ? ZadColors.green700 : null,
          ),
        ),
        IconButton(
          onPressed: onForget,
          tooltip: context.l10n.memForgetThis,
          icon: forgetting
              ? const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(ZadIcons.dismiss, size: 18),
        ),
      ],
    ),
  );
}
