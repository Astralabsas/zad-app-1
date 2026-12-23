/// Following a family member, by their yes (owner's decision, 2026-10-01):
/// the admin asks, the member answers, either stops it, and nothing shows
/// before the yes. The server enforces all of it (migration
/// 20261001130000); these widgets only ask and show.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat, NumberFormat;
import 'package:timezone/timezone.dart' as tz;
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_card.dart';
import 'package:zad/core/design/components/zad_hero_dialog.dart';
import 'package:zad/core/design/components/zad_sheet_hero.dart';
import 'package:zad/core/design/components/zad_shop_motion.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/env/zad_env.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/family_art.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/data/family_shares_remote.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/family_share.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/nearby/data/location_source.dart';
import 'package:zad/shared/places/application/child_zones.dart';
import 'package:zad/shared/places/data/background_location.dart';
import 'package:zad/shared/places/presentation/location_disclosure.dart';
import 'package:zad/shared/transactions/presentation/category_label.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';

String _aliasOf(BuildContext context, WidgetRef ref, String userId) {
  final members = ref.read(familyControllerProvider).family?.members;
  for (final m in members ?? const <FamilyMember>[]) {
    if (m.userId == userId && m.alias.isNotEmpty) return m.alias;
  }
  return context.l10n.notifShareSomeone;
}

String _scopeName(ZadL10n l, FamilyShareScope s) => switch (s) {
  FamilyShareScope.medicines => l.phMedicines,
  FamilyShareScope.spending => l.ffScopeSpending,
  FamilyShareScope.tasks => l.ffScopeTasks,
  FamilyShareScope.location => l.ffScopeLocation,
  FamilyShareScope.pantry => l.familySharePantry,
};

String _statusName(ZadL10n l, FamilyShareStatus? s) => switch (s) {
  null => l.ffStatusNone,
  FamilyShareStatus.pending => l.ffStatusPending,
  FamilyShareStatus.granted => l.ffStatusGranted,
  FamilyShareStatus.declined => l.ffStatusDeclined,
  FamilyShareStatus.revoked => l.ffStatusRevoked,
};

String _scopeLabel(BuildContext context, FamilyShareScope s) =>
    _scopeName(context.l10n, s);

String _askText(BuildContext context, FamilyShareScope s, String asker) {
  final l = context.l10n;
  return switch (s) {
    FamilyShareScope.pantry => l.familyShareAskPantry(asker),
    FamilyShareScope.location => l.ffAskLocation(asker),
    _ => l.ffAskScope(asker, _scopeName(l, s)),
  };
}

void _say(BuildContext context, String text) =>
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: Text(text)));

/// What a child reads before agreeing to share coming and going — Google
/// Play's prominent disclosure for background location, said plainly: what
/// is shared, that it works with the app closed, what is not shared, the
/// notice that stays up, and how to stop.
String locationDisclosure(ZadL10n l10n, String asker) =>
    l10n.ffLocationDisclosure(asker);

/// While-in-use, then "all the time": what zones need to fire with the app
/// closed. Each is disclosed first, on [context]; a no asks nothing. True when
/// both are granted.
Future<bool> _askLocationAlways(BuildContext context, WidgetRef ref) async {
  final source = ref.read(locationSourceProvider);
  final always = ref.read(backgroundLocationProvider);
  var access = await source.access();
  if (access == LocationAccess.denied) {
    if (!context.mounted ||
        !await discloseLocation(context, LocationUse.foreground)) {
      return false;
    }
    access = await source.request();
  }
  if (access != LocationAccess.granted) return false;
  if (await always.granted()) return true;
  if (!context.mounted ||
      !await discloseLocation(context, LocationUse.background)) {
    return false;
  }
  return await always.request();
}

/// The child's phone catching up after a yes or a stop. Failing is said, not
/// thrown: the answer itself already reached the server.
Future<bool> _syncZones(WidgetRef ref) async {
  try {
    await ref.read(childZonesSyncProvider).sync();
    return true;
  } on Object {
    return false;
  }
}

/// For the member being followed: what was asked of them, with وافق / لأ, and
/// who follows what, with «إلغاء». Nothing when there is neither.
class FamilyFollowRequestsCard extends ConsumerWidget {
  /// Creates the card.
  const new({super.key, this.kidsGeofencing = ZadEnv.kidsGeofencing});

  /// Off in a build without kids geofencing: a location request is not shown
  /// (it could not be honoured), though a share already on can still be
  /// stopped.
  final bool kidsGeofencing;

  Future<void> _act(
    BuildContext context,
    WidgetRef ref,
    Future<void> Function(FamilySharesRemote remote) action,
    String done,
  ) async {
    try {
      await action(ref.read(familySharesRemoteProvider));
      ref.invalidate(familySharesProvider);
      if (context.mounted) _say(context, done);
    } on Object {
      if (context.mounted) _say(context, context.l10n.ffServerFail);
    }
  }

  /// A yes to location goes through the disclosure first, then the two
  /// location permissions, then the zones are fetched and registered.
  Future<void> _acceptLocation(
    BuildContext context,
    WidgetRef ref,
    FamilyShare share,
  ) async {
    final agreed = await showDialog<bool>(
      context: context,
      builder: (dialog) => ZadHeroDialog(
        art: ZadArt.icon(ZadIconArt.pin, size: 64),
        tint: ZadWorldColors.family,
        scrollable: true,
        title: Text(context.l10n.ffShareTitle),
        content: Text(
          locationDisclosure(
            context.l10n,
            _aliasOf(context, ref, share.viewerId),
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(context.l10n.commonNotNow),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(context.l10n.ffAgreeContinue),
          ),
        ],
      ),
    );
    if (agreed != true || !context.mounted) return;
    // The card's own row goes once answered; the navigator stays.
    final host = Navigator.of(context, rootNavigator: true).context;
    try {
      await ref.read(familySharesRemoteProvider).answer(share.id, accept: true);
      ref.invalidate(familySharesProvider);
    } on Object {
      if (context.mounted) _say(context, context.l10n.ffServerFail);
      return;
    }
    if (!host.mounted) return;
    final always = await _askLocationAlways(host, ref);
    final synced = await _syncZones(ref);
    if (!context.mounted) return;
    _say(
      context,
      !always
          ? context.l10n.ffNeedAlways
          : synced
          ? context.l10n.ffAgreedZones
          : context.l10n.ffAgreedOffline,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(signedInUserIdProvider)();
    final shares = ref.watch(familySharesProvider).value ?? const [];
    final asked = shares
        .where(
          (s) =>
              s.ownerId == me &&
              s.status == FamilyShareStatus.pending &&
              (kidsGeofencing || s.scope != FamilyShareScope.location),
        )
        .toList();
    final following = shares
        .where((s) => s.ownerId == me && s.status == FamilyShareStatus.granted)
        .toList();
    if (asked.isEmpty && following.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: ZadSpacing.lg),
      child: ZadCard(
        color: ZadColors.mint50,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (asked.isNotEmpty) ...<Widget>[
              Row(
                children: <Widget>[
                  ZadArt.icon(ZadIconArt.bell, size: 28),
                  const SizedBox(width: ZadSpacing.sm),
                  Expanded(
                    child: Text(
                      context.l10n.ffRequestsTitle,
                      style: ZadType.titleSmall,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: ZadSpacing.xs),
              Text(
                context.l10n.ffRequestsNote,
                style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
              ),
              const SizedBox(height: ZadSpacing.sm),
              for (final s in asked)
                Padding(
                  padding: const EdgeInsets.only(bottom: ZadSpacing.sm),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          _askText(
                            context,
                            s.scope,
                            _aliasOf(context, ref, s.viewerId),
                          ),
                          style: ZadType.bodyMedium,
                        ),
                      ),
                      TextButton(
                        onPressed: () => unawaited(
                          _act(
                            context,
                            ref,
                            (r) => r.answer(s.id, accept: false),
                            context.l10n.ffDeclined,
                          ),
                        ),
                        child: Text(context.l10n.notifShareNo),
                      ),
                      FilledButton(
                        onPressed: () => unawaited(
                          s.scope == FamilyShareScope.location
                              ? _acceptLocation(context, ref, s)
                              : _act(
                                  context,
                                  ref,
                                  (r) => r.answer(s.id, accept: true),
                                  context.l10n.ffAccepted(
                                    _scopeLabel(context, s.scope),
                                  ),
                                ),
                        ),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 44),
                        ),
                        child: Text(context.l10n.ffYes),
                      ),
                    ],
                  ),
                ),
            ],
            if (following.isNotEmpty) ...<Widget>[
              if (asked.isNotEmpty) const SizedBox(height: ZadSpacing.md),
              Row(
                children: <Widget>[
                  ZadArt.icon(ZadIconArt.shield, size: 28),
                  const SizedBox(width: ZadSpacing.sm),
                  Expanded(
                    child: Text(
                      context.l10n.ffWhoFollows,
                      style: ZadType.titleSmall,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: ZadSpacing.sm),
              for (final s in following)
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        '${_aliasOf(context, ref, s.viewerId)} — '
                        '${_scopeLabel(context, s.scope)}',
                        style: ZadType.bodyMedium,
                      ),
                    ),
                    TextButton(
                      onPressed: () => unawaited(() async {
                        await _act(
                          context,
                          ref,
                          (r) => r.revoke(s.id),
                          context.l10n.ffFollowCancelled,
                        );
                        // The zones and the notice come off this phone too.
                        if (s.scope == FamilyShareScope.location) {
                          await _syncZones(ref);
                        }
                      }()),
                      child: Text(context.l10n.commonCancel),
                    ),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// For the admin, on a member's sheet: each scope's status, «اطلب متابعة»,
/// and what the member agreed to share.
class MemberFollowSection extends ConsumerWidget {
  /// Creates the section.
  const new({
    required this.ownerId,
    required this.currency,
    super.key,
    this.kidsGeofencing = ZadEnv.kidsGeofencing,
    this.followsAutomatically = false,
  });

  /// The viewer is the admin and the member a child: medicines, spending
  /// and tasks are followed without the child's answer (location keeps its
  /// consent flow).
  final bool followsAutomatically;

  bool _auto(FamilyShareScope s) =>
      followsAutomatically && s != FamilyShareScope.location;

  FamilyShareStatus? _status(FollowedMember view, FamilyShareScope s) =>
      _auto(s) &&
          (view.statusOf(s) == null ||
              view.statusOf(s) == FamilyShareStatus.pending)
      ? FamilyShareStatus.granted
      : view.statusOf(s);

  List<FamilyShareScope> _scopes(FollowedMember view) => <FamilyShareScope>[
    for (final s in view.followableIn(kidsGeofencing: kidsGeofencing))
      if (s != FamilyShareScope.pantry || !followsAutomatically) s,
  ];

  /// The member.
  final String ownerId;

  /// Whether this build offers children's zones ([ZadEnv.kidsGeofencing]).
  final bool kidsGeofencing;

  /// For the spending figures.
  final String currency;

  Future<void> _ask(
    BuildContext context,
    WidgetRef ref,
    FollowedMember view,
  ) async {
    final askable = <FamilyShareScope>{
      for (final s in _scopes(view))
        if (!_auto(s))
          if (view.statusOf(s) case final st when st == null || st.canAskAgain)
            s,
    };
    final chosen = await showModalBottomSheet<Set<FamilyShareScope>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _AskSheet(askable: askable),
    );
    if (chosen == null || chosen.isEmpty) return;
    try {
      final sent = await ref
          .read(familySharesRemoteProvider)
          .request(ownerId, chosen);
      ref.invalidate(followedMemberProvider(ownerId));
      if (context.mounted) {
        // The server's word: 'granted' is followed at once, else it waits.
        _say(
          context,
          sent.status == 'granted'
              ? context.l10n.familyFollowStarted
              : context.l10n.ffRequestSent,
        );
      }
    } on Object {
      if (context.mounted) _say(context, context.l10n.ffRequestFailed);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(followedMemberProvider(ownerId));
    final view = async.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            ZadArt.icon(ZadIconArt.family, size: 24),
            const SizedBox(width: 6),
            Text(context.l10n.ffFollowing, style: ZadType.titleSmall),
          ],
        ),
        const SizedBox(height: ZadSpacing.sm),
        if (view == null)
          FamilyArtLine(
            art: ZadIconArt.shield,
            loading: !async.hasError,
            text: async.hasError
                ? context.l10n.ffFollowLoadFailed
                : context.l10n.ffFollowLoading,
          )
        else ...<Widget>[
          Wrap(
            spacing: ZadSpacing.sm,
            runSpacing: ZadSpacing.xs,
            children: <Widget>[
              for (final scope in _scopes(view))
                Chip(
                  label: Text(
                    '${_scopeLabel(context, scope)}: '
                    '${_statusName(context.l10n, _status(view, scope))}',
                    style: ZadType.labelSmall,
                  ),
                ),
            ],
          ),
          if (_scopes(view).any(
            (s) =>
                !_auto(s) &&
                (view.statusOf(s) == null || view.statusOf(s)!.canAskAgain),
          ))
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => unawaited(_ask(context, ref, view)),
                icon: const Icon(Icons.person_add_alt, size: 18),
                label: Text(context.l10n.ffAskFollow),
              ),
            ),
          // Where the pantry yes shows up: the server's partner alert lands
          // in the notification centre (`partnerPantryAlert`).
          if (view.statusOf(FamilyShareScope.pantry) ==
              FamilyShareStatus.granted)
            _PantryAlertNote(),
          if (view.medicines case final meds?) _Medicines(meds: meds),
          if (view.spent30d case final spent?)
            _Spending(
              spent: spent,
              top: view.topCategories,
              currency: currency,
            ),
          if (view.appointments case final appts?)
            _Tasks(appointments: appts, choresOpen: view.choresOpen ?? 0),
          if (view.zones case final zones?)
            _Zones(memberId: ownerId, zones: zones),
        ],
      ],
    );
  }
}

class _PantryAlertNote extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: ZadSpacing.md),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(context.l10n.familyPantryAlertHint, style: ZadType.bodySmall),
        TextButton.icon(
          onPressed: () =>
              unawaited(ZadScreens.showNotificationCenter(context)),
          style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
          icon: const Icon(Icons.notifications_none, size: 18),
          label: Text(context.l10n.familyPantryOpenNotifications),
        ),
      ],
    ),
  );
}

class _AskSheet extends StatefulWidget {
  const new({required this.askable});

  final Set<FamilyShareScope> askable;

  @override
  State<_AskSheet> createState() => _AskSheetState();
}

class _AskSheetState extends State<_AskSheet> {
  late final Set<FamilyShareScope> _chosen = <FamilyShareScope>{
    ...widget.askable,
  };

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(ZadSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ZadSheetHero(
            art: ZadArt.icon(ZadIconArt.shield, size: 64),
            tint: ZadWorldColors.family,
            title: context.l10n.ffAskWhat,
            line: context.l10n.ffAskLine,
          ),
          const SizedBox(height: ZadSpacing.md),
          for (final s in widget.askable)
            CheckboxListTile(
              value: _chosen.contains(s),
              onChanged: (v) => setState(
                () => (v ?? false) ? _chosen.add(s) : _chosen.remove(s),
              ),
              title: Text(_scopeLabel(context, s)),
              contentPadding: EdgeInsets.zero,
            ),
          const SizedBox(height: ZadSpacing.md),
          FilledButton(
            onPressed: _chosen.isEmpty
                ? null
                : () => Navigator.of(context).pop(_chosen),
            style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
            child: Text(context.l10n.ffAskSend),
          ),
        ],
      ),
    ),
  );
}

String _doseMark(ZadL10n l, FollowedDoseState state) => switch (state) {
  FollowedDoseState.taken => '✓',
  FollowedDoseState.skipped => '—',
  FollowedDoseState.missed => l.ffDoseMissed,
  FollowedDoseState.due => l.ffDoseDue,
  FollowedDoseState.upcoming => '…',
};

/// «فيتامين: 08:00 ✓ · 20:00 …».
String _doseLine(ZadL10n l, FollowedMedicine m) {
  if (m.today.isEmpty) return l.ffNoSchedule(m.name);
  final slots = m.today.map((t) => '${t.time} ${_doseMark(l, t.state)}');
  return '${m.name}: ${slots.join(' · ')}';
}

class _Medicines extends StatelessWidget {
  const new({required this.meds});

  final List<FollowedMedicine> meds;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: ZadSpacing.md),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            ZadArt.icon(ZadIconArt.pill, size: 24),
            const SizedBox(width: ZadSpacing.sm),
            Expanded(
              child: Text(context.l10n.ffMedsToday, style: ZadType.labelLarge),
            ),
          ],
        ),
        const SizedBox(height: ZadSpacing.xs),
        if (meds.isEmpty)
          FamilyArtLine(art: ZadIconArt.pill, text: context.l10n.ffNoMeds),
        for (final m in meds)
          Padding(
            padding: const EdgeInsets.only(bottom: ZadSpacing.xs),
            child: Text(_doseLine(context.l10n, m), style: ZadType.bodyMedium),
          ),
      ],
    ),
  );
}

class _Spending extends StatelessWidget {
  const new({required this.spent, required this.top, required this.currency});

  final double spent;
  final List<({String category, double amount})> top;
  final String currency;

  String _money(double v) =>
      '${NumberFormat('#,##0', 'en').format(v)} $currency'.trim();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: ZadSpacing.md),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            ZadArt.icon(ZadIconArt.chart, size: 24),
            const SizedBox(width: ZadSpacing.sm),
            Expanded(
              child: Text(context.l10n.ffSpend30, style: ZadType.labelLarge),
            ),
          ],
        ),
        const SizedBox(height: ZadSpacing.xs),
        Text(_money(spent), style: ZadType.titleMedium),
        if (top.isNotEmpty)
          Text(
            top
                .map(
                  (c) =>
                      '${categoryLabel(context.l10n, c.category)} '
                      '${_money(c.amount)}',
                )
                .join(' · '),
            style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
          ),
      ],
    ),
  );
}

class _Tasks extends StatelessWidget {
  const new({required this.appointments, required this.choresOpen});

  final List<({String title, DateTime? startsAt})> appointments;
  final int choresOpen;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: ZadSpacing.md),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            ZadArt.icon(ZadIconArt.calendar, size: 24),
            const SizedBox(width: ZadSpacing.sm),
            Expanded(
              child: Text(context.l10n.ffTasksAppts, style: ZadType.labelLarge),
            ),
          ],
        ),
        const SizedBox(height: ZadSpacing.xs),
        Text(
          choresOpen == 0
              ? context.l10n.ffNoChoresOpen
              : context.l10n.ffChoresStillOpen(choresOpen),
          style: ZadType.bodyMedium,
        ),
        for (final a in appointments)
          Text(
            '• ${a.title}',
            style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
          ),
      ],
    ),
  );
}

/// «تقرير العيلة» in one line per member — what [view] shows of them, or what
/// is still to be asked. Pure, so it can be tested without a server.
String familyReportLine(
  FollowedMember? view,
  String currency, {
  String? pantryLine,
  ZadL10n? l10n,
}) {
  final l = l10n ?? zadL10nArabic;
  if (view == null) return l.ffLoadingShort;
  final parts = <String>[];
  if (view.medicines case final meds?) {
    final slots = [for (final m in meds) ...m.today];
    final taken = slots.where((s) => s.state == FollowedDoseState.taken).length;
    final missed = slots
        .where((s) => s.state == FollowedDoseState.missed)
        .length;
    final late = missed > 0 ? l.ffLateDoses(missed) : '';
    parts.add(
      slots.isEmpty
          ? l.ffNoDosesToday
          : l.ffDosesCount(taken, slots.length, late),
    );
  }
  if (view.spent30d case final spent?) {
    parts.add(
      l.ffSpent30(
        '${NumberFormat('#,##0', 'en').format(spent)} $currency'.trim(),
      ),
    );
  }
  if (view.choresOpen case final open?) {
    parts.add(open == 0 ? l.ffNoChoresOpen : l.ffChoresOpen(open));
  }
  if (view.zones case final zones? when zones.isNotEmpty) {
    parts.add(
      zones
          .map(
            (z) => switch (z.state) {
              ZoneState.inside => l.ffZoneInside(z.label),
              ZoneState.left => l.ffZoneLeft(z.label),
              ZoneState.unknown => l.ffZoneUnknown(z.label),
            },
          )
          .join(l.ffSep),
    );
  }
  // A pantry yes has no figures here (its alerts go to notifications), but
  // it is a yes: the line must not read as «agreed to nothing».
  if (view.statusOf(FamilyShareScope.pantry) == FamilyShareStatus.granted &&
      pantryLine != null) {
    parts.add(pantryLine);
  }
  if (parts.isEmpty) return l.ffNothingAgreed;
  final missing = <String>[
    for (final s in view.followable)
      if (s != FamilyShareScope.pantry &&
          view.statusOf(s) != FamilyShareStatus.granted)
        _scopeName(l, s),
  ];
  return [
    ...parts,
    if (missing.isNotEmpty) l.ffNotShared(missing.join(l.ffSep)),
  ].join(' · ');
}

/// Opens «تقرير العيلة» for the admin.
Future<void> showFamilyReport(BuildContext context, String currency) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _FamilyReportSheet(currency: currency),
    );

class _FamilyReportSheet extends ConsumerWidget {
  const new({required this.currency});

  final String currency;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(signedInUserIdProvider)();
    final members = <FamilyMember>[
      for (final m
          in ref.watch(familyControllerProvider).family?.members ??
              const <FamilyMember>[])
        if (m.userId != me) m,
    ];
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      builder: (_, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.all(ZadSpacing.xl),
        children: <Widget>[
          ZadSheetHero(
            art: ZadArt.icon(ZadIconArt.chart, size: 64),
            tint: ZadWorldColors.family,
            title: context.l10n.ffReportTitle,
            line: context.l10n.ffReportLine,
          ),
          const SizedBox(height: ZadSpacing.lg),
          if (members.isEmpty)
            FamilyArtLine(
              art: ZadIconArt.family,
              text: context.l10n.ffReportNobody,
              style: ZadType.bodyMedium.copyWith(color: ZadColors.inkMuted),
            ),
          for (final (i, m) in members.indexed)
            ZadSlideIn(
              key: ValueKey<String>('report-${m.id}'),
              index: i,
              child: Padding(
                padding: const EdgeInsets.only(bottom: ZadSpacing.md),
                child: ZadCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        m.alias.isEmpty ? context.l10n.ffFamilyMember : m.alias,
                        style: ZadType.titleSmall,
                      ),
                      const SizedBox(height: ZadSpacing.xs),
                      Text(
                        familyReportLine(
                          ref.watch(followedMemberProvider(m.userId)).value,
                          currency,
                          pantryLine: context.l10n.familyReportPantry,
                          l10n: context.l10n,
                        ),
                        style: ZadType.bodySmall.copyWith(
                          color: ZadColors.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

String _weekday(ZadL10n l, int d) => switch (d) {
  0 => l.ffWd0,
  1 => l.ffWd1,
  2 => l.ffWd2,
  3 => l.ffWd3,
  4 => l.ffWd4,
  5 => l.ffWd5,
  _ => l.ffWd6,
};

/// «جوه من 7:45» / «خرج 11:20» / «خرج امبارح 13:10» — the zone's last state,
/// in the account's market zone. Pure, for tests.
String zoneStateLine(
  FollowedZone z,
  tz.Location zone,
  DateTime now, {
  ZadL10n? l10n,
}) {
  final l = l10n ?? zadL10nArabic;
  final since = z.since;
  if (z.state == ZoneState.unknown || since == null) {
    return l.ffNoEntryYet;
  }
  final at = tz.TZDateTime.from(since.toUtc(), zone);
  final today = tz.TZDateTime.from(now.toUtc(), zone);
  final time = DateFormat('HH:mm').format(at);
  final sameDay =
      at.year == today.year && at.month == today.month && at.day == today.day;
  final day = sameDay ? '' : '${_weekday(l, at.weekday % 7)} ';
  return z.state == ZoneState.inside
      ? l.ffInsideSince(day, time)
      : l.ffLeftAt(day, time);
}

/// The parent's view of a child's zones: each one's last state, «شيل», and
/// «ضيف نطاق».
class _Zones extends ConsumerWidget {
  const new({required this.memberId, required this.zones});

  final String memberId;
  final List<FollowedZone> zones;

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final draft = await showModalBottomSheet<_ZoneDraft>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _AddZoneSheet(),
    );
    if (draft == null) return;
    try {
      await ref
          .read(familySharesRemoteProvider)
          .saveZone(
            memberId: memberId,
            label: draft.label,
            kind: draft.kind,
            lat: draft.lat,
            lon: draft.lon,
            radiusM: draft.radiusM,
            days: draft.days,
            from: draft.from,
            to: draft.to,
          );
      ref.invalidate(followedMemberProvider(memberId));
      if (context.mounted) {
        _say(context, context.l10n.ffZoneSaved(draft.label));
      }
    } on Object {
      if (context.mounted) _say(context, context.l10n.ffZoneSaveFailed);
    }
  }

  Future<void> _remove(
    BuildContext context,
    WidgetRef ref,
    FollowedZone z,
  ) async {
    try {
      await ref.read(familySharesRemoteProvider).deleteZone(z.id);
      ref.invalidate(followedMemberProvider(memberId));
      if (context.mounted) _say(context, context.l10n.ffZoneRemoved(z.label));
    } on Object {
      if (context.mounted) _say(context, context.l10n.ffZoneRemoveFailed);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final zone = tz.getLocation(ref.watch(accountTimeZoneProvider));
    final now = ref.read(nowProvider)();
    return Padding(
      padding: const EdgeInsets.only(top: ZadSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              ZadArt.icon(ZadIconArt.pin, size: 24),
              const SizedBox(width: ZadSpacing.sm),
              Expanded(
                child: Text(context.l10n.ffPlaces, style: ZadType.labelLarge),
              ),
            ],
          ),
          const SizedBox(height: ZadSpacing.xs),
          if (zones.isEmpty)
            FamilyArtLine(art: ZadIconArt.school, text: context.l10n.ffNoZones),
          for (final z in zones)
            Row(
              children: <Widget>[
                Icon(
                  z.state == ZoneState.left
                      ? Icons.directions_walk
                      : Icons.place_outlined,
                  size: 18,
                  color: z.state == ZoneState.left
                      ? ZadColors.mustardOchre
                      : ZadColors.forestEmerald,
                ),
                const SizedBox(width: ZadSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(z.label, style: ZadType.bodyMedium),
                      Text(
                        zoneStateLine(z, zone, now, l10n: context.l10n),
                        style: ZadType.bodySmall.copyWith(
                          color: ZadColors.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => unawaited(_remove(context, ref, z)),
                  tooltip: context.l10n.ffRemoveZone,
                  icon: const Icon(ZadIcons.dismiss, size: 18),
                ),
              ],
            ),
          if (zones.length < 5)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => unawaited(_add(context, ref)),
                icon: const Icon(Icons.add_location_alt_outlined, size: 18),
                label: Text(context.l10n.ffAddZone),
              ),
            ),
        ],
      ),
    );
  }
}

/// What «ضيف نطاق» returns.
typedef _ZoneDraft = ({
  String label,
  String kind,
  double lat,
  double lon,
  int radiusM,
  List<int> days,
  String from,
  String to,
});

const List<String> _zoneKinds = <String>['school', 'club', 'home', 'other'];

String _zoneKindLabel(ZadL10n l, String kind) => switch (kind) {
  'school' => l.ffKindSchool,
  'club' => l.ffKindClub,
  'home' => l.placesOrbitHome,
  _ => l.ffKindOther,
};

/// A new zone: its name, the parent's own position as its centre (they stand
/// at the school), how wide, and the days and hours a leaving is worth an
/// alert.
class _AddZoneSheet extends ConsumerStatefulWidget {
  const new();

  @override
  ConsumerState<_AddZoneSheet> createState() => _AddZoneSheetState();
}

class _AddZoneSheetState extends ConsumerState<_AddZoneSheet> {
  final TextEditingController _label = TextEditingController();
  String _kind = 'school';
  int _radius = 150;
  // extract(dow): Sunday = 0. Egypt's and the Gulf's school week.
  final Set<int> _days = <int>{0, 1, 2, 3, 4};
  TimeOfDay _from = const TimeOfDay(hour: 7, minute: 30);
  TimeOfDay _to = const TimeOfDay(hour: 14, minute: 30);
  ({double lat, double lon})? _point;
  bool _locating = false;
  String? _problem;

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  String _hhmm(TimeOfDay t) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(t.hour)}:${two(t.minute)}';
  }

  Future<void> _here() async {
    setState(() {
      _locating = true;
      _problem = null;
    });
    final source = ref.read(locationSourceProvider);
    var access = await source.access();
    if (access == LocationAccess.denied &&
        mounted &&
        await discloseLocation(context, LocationUse.foreground)) {
      access = await source.request();
    }
    final fix = access == LocationAccess.granted
        ? await source.current() ?? await source.lastKnown()
        : null;
    if (!mounted) return;
    setState(() {
      _locating = false;
      _point = fix == null ? _point : (lat: fix.at.lat, lon: fix.at.lon);
      _problem = fix == null ? context.l10n.ffNoLocation : null;
    });
  }

  Future<void> _pick({required bool from}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: from ? _from : _to,
    );
    if (picked == null || !mounted) return;
    setState(() => from ? _from = picked : _to = picked);
  }

  bool get _hoursOk =>
      _from.hour * 60 + _from.minute < _to.hour * 60 + _to.minute;

  @override
  Widget build(BuildContext context) {
    final point = _point;
    final canSave =
        _label.text.trim().isNotEmpty &&
        point != null &&
        _days.isNotEmpty &&
        _hoursOk;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(ZadSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              ZadSheetHero(
                art: ZadArt.icon(ZadIconArt.pin, size: 64),
                tint: ZadWorldColors.family,
                title: context.l10n.ffNewZone,
                line: context.l10n.ffNewZoneLine,
              ),
              const SizedBox(height: ZadSpacing.md),
              TextField(
                controller: _label,
                maxLength: 40,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: context.l10n.ffZoneName,
                  hintText: context.l10n.ffZoneNameHint,
                ),
              ),
              Wrap(
                spacing: ZadSpacing.sm,
                children: <Widget>[
                  for (final k in _zoneKinds)
                    ChoiceChip(
                      label: Text(_zoneKindLabel(context.l10n, k)),
                      selected: _kind == k,
                      onSelected: (_) => setState(() => _kind = k),
                    ),
                ],
              ),
              const SizedBox(height: ZadSpacing.md),
              FilledButton.tonalIcon(
                onPressed: _locating ? null : () => unawaited(_here()),
                style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                icon: _locating
                    ? const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.my_location, size: 18),
                label: Text(
                  point == null
                      ? context.l10n.ffUseHere
                      : context.l10n.ffPlaceSet,
                ),
              ),
              Text(
                _problem ?? context.l10n.ffMustBeThere,
                style: ZadType.bodySmall.copyWith(
                  color: _problem == null
                      ? ZadColors.inkMuted
                      : ZadColors.terracottaRust,
                ),
              ),
              const SizedBox(height: ZadSpacing.md),
              Text(context.l10n.ffRadius, style: ZadType.labelLarge),
              Wrap(
                spacing: ZadSpacing.sm,
                children: <Widget>[
                  for (final r in const <int>[150, 300, 500])
                    ChoiceChip(
                      label: Text(context.l10n.ffMeters(r)),
                      selected: _radius == r,
                      onSelected: (_) => setState(() => _radius = r),
                    ),
                ],
              ),
              const SizedBox(height: ZadSpacing.md),
              Text(context.l10n.ffAlertDays, style: ZadType.labelLarge),
              Wrap(
                spacing: ZadSpacing.xs,
                children: <Widget>[
                  for (var d = 0; d < 7; d++)
                    FilterChip(
                      label: Text(_weekday(context.l10n, d)),
                      selected: _days.contains(d),
                      onSelected: (on) =>
                          setState(() => on ? _days.add(d) : _days.remove(d)),
                    ),
                ],
              ),
              const SizedBox(height: ZadSpacing.md),
              Text(context.l10n.ffAlertHours, style: ZadType.labelLarge),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => unawaited(_pick(from: true)),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      child: Text(context.l10n.ffFrom(_hhmm(_from))),
                    ),
                  ),
                  const SizedBox(width: ZadSpacing.sm),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => unawaited(_pick(from: false)),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      child: Text(context.l10n.ffTo(_hhmm(_to))),
                    ),
                  ),
                ],
              ),
              if (!_hoursOk)
                Text(
                  context.l10n.ffHoursOrder,
                  style: ZadType.bodySmall.copyWith(
                    color: ZadColors.terracottaRust,
                  ),
                ),
              const SizedBox(height: ZadSpacing.lg),
              FilledButton(
                onPressed: !canSave
                    ? null
                    : () => Navigator.of(context).pop<_ZoneDraft>((
                        label: _label.text.trim(),
                        kind: _kind,
                        lat: point.lat,
                        lon: point.lon,
                        radiusM: _radius,
                        days: (_days.toList()..sort()),
                        from: _hhmm(_from),
                        to: _hhmm(_to),
                      )),
                style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                child: Text(context.l10n.ffSaveZone),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What a writer reads before letting زاد read their family-chat messages:
/// whose messages, what for, that they go to an AI model, that the family
/// sees the yes, and how to stop.
String chatReadingDisclosure(ZadL10n l10n) => l10n.ffChatDisclosure;

/// «زاد بيقرا رسايل: بابا، ماما» at the top of the family chat, with this
/// account's own switch (migration 20261003120000). Nothing while it loads
/// or when the server cannot be reached.
class FamilyChatConsentStrip extends ConsumerWidget {
  /// Creates the strip.
  const new({super.key});

  Future<void> _set(BuildContext context, WidgetRef ref, bool on) async {
    if (on) {
      final agreed = await showDialog<bool>(
        context: context,
        builder: (dialog) => ZadHeroDialog(
          art: ZadArt.icon(ZadIconArt.chat, size: 64),
          tint: ZadWorldColors.family,
          scrollable: true,
          title: Text(context.l10n.ffChatReadTitle),
          content: Text(chatReadingDisclosure(context.l10n)),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialog).pop(false),
              child: Text(context.l10n.commonNotNow),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialog).pop(true),
              child: Text(context.l10n.commuteConsentAgree),
            ),
          ],
        ),
      );
      if (agreed != true || !context.mounted) return;
    }
    try {
      await ref.read(familySharesRemoteProvider).setChatConsent(on: on);
      ref.invalidate(familyChatConsentProvider);
      if (context.mounted) {
        _say(context, on ? context.l10n.ffChatOn : context.l10n.ffChatOff);
      }
    } on Object {
      if (context.mounted) _say(context, context.l10n.ffServerFail);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final consent = ref.watch(familyChatConsentProvider).value;
    if (consent == null) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      color: ZadColors.mint50,
      padding: const EdgeInsetsDirectional.only(
        start: ZadSpacing.lg,
        end: ZadSpacing.xs,
      ),
      child: Row(
        children: <Widget>[
          ZadArt.icon(ZadIconArt.chat, size: 20),
          const SizedBox(width: ZadSpacing.sm),
          Expanded(
            child: Text(
              consent.readers.isEmpty
                  ? context.l10n.ffChatNobody
                  : context.l10n.ffChatReaders(
                      consent.readers.join(context.l10n.ffSep),
                    ),
              style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
            ),
          ),
          TextButton(
            onPressed: () => unawaited(_set(context, ref, !consent.mine)),
            style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
            child: Text(
              consent.mine ? context.l10n.ffChatStop : context.l10n.ffChatStart,
            ),
          ),
        ],
      ),
    );
  }
}
