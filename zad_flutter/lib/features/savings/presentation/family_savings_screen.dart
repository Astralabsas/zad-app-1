/// صناديق التجميع + تحديات العائلة المالية — Kotlin's `SinkingFundsCard` and
/// `FinancialChallengesCard`, which BrainFamilyScreen puts behind its savings
/// icon on the family tab.
///
/// Sinking funds are a family's shared buckets (`sinking_funds`), each one
/// optionally tied to an upcoming season (`seasonal_events` and their
/// windows). Financial challenges (`family_financial_challenges`) progress
/// only through `zad_contribute_to_challenge`, which also pays the reward
/// once — since `20260921150000` the client cannot write progress itself.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_field_dialog.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/savings/data/family_savings_door.dart';
import 'package:zad/features/savings/presentation/savings_jar_scene.dart';
import 'package:zad/features/savings/presentation/savings_scene.dart';
import 'package:zad/shared/ads/application/interstitials.dart';
import 'package:zad/shared/ads/presentation/ad_slots.dart';
import 'package:zad/shared/campaigns/application/market_season.dart';
import 'package:zad/shared/campaigns/domain/campaign.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_format.dart';
import 'package:zad/shared/navigation/pending_add_form.dart';
import 'package:zad/shared/worlds/world_scaffold.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// Opens the page.
Future<void> showFamilySavingsScreen(BuildContext context) =>
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const FamilySavingsScreen()),
    );

/// An upcoming season a fund can be tied to.
typedef _Season = ({String id, String name, DateTime start});

String _seasonName(ZadL10n l10n, String? slug, String name) => switch (slug) {
  'ramadan' => l10n.famSavRamadan,
  'eid_al_fitr' => l10n.famSavEidAlFitr,
  'eid_al_adha' => l10n.famSavEidAlAdha,
  'back_to_school' => l10n.famSavBackToSchool,
  _ => name,
};

double _num(Object? v) => (v as num?)?.toDouble() ?? 0;

bool _isDone(Map<String, dynamic> fund) {
  final target = _num(fund['target_amount']);
  return _num(fund['current_amount']) / (target < 1 ? 1 : target) >= 1;
}

/// How much of all the funds' targets is saved (0..1); null with no target.
/// A fund over its target counts as full, never more.
@visibleForTesting
double? savedShare(List<Map<String, dynamic>> funds) {
  var saved = 0.0;
  var goal = 0.0;
  for (final fund in funds) {
    final target = _num(fund['target_amount']);
    if (target <= 0) continue;
    goal += target;
    saved += _num(fund['current_amount']).clamp(0, target);
  }
  return goal == 0 ? null : saved / goal;
}

/// The page.
class FamilySavingsScreen extends StatefulWidget {
  /// Creates the page.
  const new({super.key});

  @override
  State<FamilySavingsScreen> createState() => _ScreenState();
}

class _ScreenState extends State<FamilySavingsScreen> {
  // Saved over targets across the funds, for the jar; null until there is one.
  final ValueNotifier<double?> _saved = ValueNotifier<double?>(null);

  @override
  void dispose() {
    _saved.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    body: ZadWorldScaffold(
      world: ZadWorld.family,
      sisters: true,
      title: context.l10n.familyToolSavings,
      scene: (loop) => SavingsJarScene(loop, _saved),
      bottomInset: 120,
      slivers: <Widget>[
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            ZadSpacing.gutter,
            ZadSpacing.xs,
            ZadSpacing.gutter,
            0,
          ),
          sliver: SliverList(
            delegate: SliverChildListDelegate.fixed(<Widget>[
              SinkingFundsCard(saved: _saved),
              const SizedBox(height: ZadSpacing.md),
              const FinancialChallengesCard(),
              const ZadPageEndAd(),
            ]),
          ),
        ),
      ],
    ),
  );
}

class _Card extends StatelessWidget {
  const new({required this.children, this.icon, this.title, this.action});

  final Widget? icon;
  final String? title;
  final Widget? action;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: ZadColors.surface.withValues(alpha: 0.9),
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: ZadColors.ink.withValues(alpha: 0.08)),
    ),
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (title != null || action != null) ...<Widget>[
            SizedBox(
              width: double.infinity,
              // Side by side, or the button under a title it would squeeze.
              child: OverflowBar(
                alignment: MainAxisAlignment.spaceBetween,
                overflowSpacing: ZadSpacing.xs,
                children: <Widget>[
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      ?icon,
                      if (icon != null) const SizedBox(width: ZadSpacing.sm),
                      Flexible(
                        child: Text(
                          title ?? '',
                          style: ZadType.titleMedium.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  ?action,
                ],
              ),
            ),
            const SizedBox(height: ZadSpacing.md),
          ],
          ...children,
        ],
      ),
    ),
  );
}

class _Progress extends StatelessWidget {
  const new({required this.fraction, required this.done});

  final double fraction;
  final bool done;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(3),
    child: TweenAnimationBuilder<double>(
      tween: Tween<double>(end: fraction.clamp(0, 1)),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => LinearProgressIndicator(
        value: v,
        minHeight: 6,
        color: done ? ZadColors.green600 : ZadColors.green700,
        backgroundColor: ZadColors.green700.withValues(alpha: 0.12),
      ),
    ),
  );
}

/// The controller lives in [showFieldDialog]'s state: made in `builder` it
/// was a new, empty one on every rebuild — the keyboard opening wiped what
/// had been typed.
Future<double?> _askAmount(BuildContext context, String title, String label) =>
    showFieldDialog<double>(
      context: context,
      initial: const <String>[''],
      builder: (dialogContext, fields) {
        final c = fields[0];
        return AlertDialog(
          title: Text(
            title,
            style: ZadType.titleLarge.copyWith(fontWeight: FontWeight.w700),
          ),
          content: TextField(
            controller: c,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: label,
              border: const OutlineInputBorder(),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(dialogContext.l10n.commonCancel),
            ),
            FilledButton(
              onPressed: () {
                final v = double.tryParse(c.text.trim());
                if (v != null && v > 0) Navigator.of(dialogContext).pop(v);
              },
              child: Text(dialogContext.l10n.commonSave),
            ),
          ],
        );
      },
    );

// ── Sinking funds ───────────────────────────────────────────────────────────

/// Kotlin's `SinkingFundsCard`.
class SinkingFundsCard extends ConsumerStatefulWidget {
  /// Creates the card.
  const new({this.saved, super.key});

  /// Told how much of all the targets is saved (0..1), after each read.
  final ValueNotifier<double?>? saved;

  @override
  ConsumerState<SinkingFundsCard> createState() => _FundsState();
}

class _FundsState extends ConsumerState<SinkingFundsCard> {
  List<Map<String, dynamic>> _funds = const <Map<String, dynamic>>[];
  List<_Season> _seasons = const <_Season>[];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(_load));
    if (ref.read(pendingAddFormProvider.notifier).take('savings')) {
      unawaited(Future<void>.microtask(_create));
    }
  }

  Future<void> _load() async {
    final l10n = context.l10n;
    final familyId = ref.read(familyControllerProvider).family?.id;
    if (familyId == null) return;
    final client = ref.read(supabaseClientProvider);
    try {
      final funds = await client
          .from('sinking_funds')
          .select()
          .eq('family_id', familyId)
          .eq('is_active', true);
      if (mounted) {
        setState(() => _funds = funds);
        widget.saved?.value = savedShare(funds);
      }
    } on Object catch (e) {
      debugPrint('sinking_funds read failed: $e');
    }
    if (mounted) setState(() => _loaded = true);
    try {
      // Kotlin's getUpcomingSeasonalEvents: the next window of a recurring
      // event, or a one-off's own date, within 90 days.
      final events = await client.from('seasonal_events').select();
      final windows = await client.from('seasonal_event_windows').select();
      final now = DateTime.now().toUtc();
      final horizon = now.add(const Duration(days: 90));
      bool upcoming(DateTime d) => !d.isBefore(now) && d.isBefore(horizon);
      final seasons = <_Season>[];
      for (final e in events) {
        final fam = e['family_id'];
        if (fam != null && '$fam' != familyId) continue;
        final id = '${e['id']}';
        final name = _seasonName(l10n, e['slug'] as String?, '${e['name']}');
        if (e['is_recurring'] == true) {
          DateTime? next;
          for (final w in windows.where((w) => '${w['event_id']}' == id)) {
            final s = DateTime.tryParse('${w['start_date']}');
            if (s != null &&
                upcoming(s) &&
                (next == null || s.isBefore(next))) {
              next = s;
            }
          }
          if (next != null) seasons.add((id: id, name: name, start: next));
        } else {
          final s = DateTime.tryParse('${e['start_date']}');
          if (s != null && upcoming(s)) {
            seasons.add((id: id, name: name, start: s));
          }
        }
      }
      seasons.sort((a, b) => a.start.compareTo(b.start));
      if (mounted) setState(() => _seasons = seasons);
    } on Object catch (e) {
      debugPrint('seasonal events read failed: $e');
    }
  }

  Future<void> _create() async {
    final familyId = ref.read(familyControllerProvider).family?.id;
    if (familyId == null) return;
    final result = await showDialog<(String, double, _Season?)>(
      context: context,
      builder: (_) => _NewFundDialog(seasons: _seasons),
    );
    if (result == null) return;
    final client = ref.read(supabaseClientProvider);
    try {
      await addFund(
        client,
        familyId: familyId,
        name: result.$1,
        target: result.$2,
        eventId: result.$3?.id,
        targetDate: result.$3?.start,
      );
    } on Object catch (e) {
      debugPrint('sinking fund insert failed: $e');
    }
    await _load();
  }

  Future<void> _contribute(Map<String, dynamic> fund) async {
    final amount = await _askAmount(
      context,
      context.l10n.famSavAddAmount,
      context.l10n.famSavAmount,
    );
    if (amount == null) return;
    try {
      await contributeToFund(
        ref.read(supabaseClientProvider),
        '${fund['id']}',
        amount,
      );
      // A natural break; the pacer and kids mode decide if an ad shows.
      unawaited(
        ref.read(interstitialsProvider).atBreak(InterstitialBreak.savingsSaved),
      );
    } on Object catch (e) {
      debugPrint('sinking fund contribute failed: $e');
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final family = ref.watch(familyControllerProvider).family;
    final currency = familyCurrency(ref);
    // No heading: the page's own title already names the funds.
    return _Card(
      action: family == null
          ? null
          : FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
              onPressed: () => unawaited(_create()),
              child: Text(context.l10n.famSavNewFund),
            ),
      children: <Widget>[
        if (family == null)
          _Hint(context.l10n.famSavJoinFamily)
        else ...<Widget>[
          SavingsScene(
            phase: !_loaded
                ? SavingsPhase.waiting
                : _funds.isEmpty
                ? SavingsPhase.empty
                : SavingsPhase.result,
            done: _funds.where(_isDone).length,
            total: _funds.length,
          ),
          for (final fund in _funds)
            () {
              final current = _num(fund['current_amount']);
              final target = _num(fund['target_amount']);
              final fraction = current / (target < 1 ? 1 : target);
              final done = fraction >= 1;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: ZadSpacing.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            '${fund['name']}',
                            style: ZadType.bodyMedium.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (done)
                          Text(
                            context.l10n.famSavFundDone,
                            style: ZadType.labelSmall.copyWith(
                              color: ZadColors.green600,
                            ),
                          )
                        else
                          TextButton(
                            onPressed: () => unawaited(_contribute(fund)),
                            child: Text(context.l10n.famSavAddAmount),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    _Progress(fraction: fraction, done: done),
                    const SizedBox(height: ZadSpacing.xs),
                    Text(
                      context.l10n.famSavProgress(
                        familyMoney(current, currency),
                        familyMoney(target, currency),
                      ),
                      style: ZadType.labelSmall.copyWith(
                        color: ZadColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              );
            }(),
        ],
      ],
    );
  }
}

class _Hint extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted));
}

class _NewFundDialog extends StatefulWidget {
  const new({required this.seasons});

  final List<_Season> seasons;

  @override
  State<_NewFundDialog> createState() => _NewFundState();
}

class _NewFundState extends State<_NewFundDialog> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _target = TextEditingController();
  String? _season;

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      context.l10n.famSavNewFund,
      style: ZadType.titleLarge.copyWith(fontWeight: FontWeight.w700),
    ),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          TextField(
            controller: _name,
            decoration: InputDecoration(
              labelText: context.l10n.famSavNameLabel,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: ZadSpacing.md),
          TextField(
            controller: _target,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: context.l10n.famSavTargetLabel,
              border: const OutlineInputBorder(),
            ),
          ),
          if (widget.seasons.isNotEmpty) ...<Widget>[
            const SizedBox(height: ZadSpacing.md),
            Text(
              context.l10n.famSavLinkSeason,
              style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
            ),
            RadioGroup<String>(
              groupValue: _season,
              onChanged: (v) => setState(() => _season = v),
              child: Column(
                children: <Widget>[
                  for (final s in widget.seasons)
                    RadioListTile<String>(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: s.id,
                      title: Text(s.name, style: ZadType.bodySmall),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    ),
    actions: <Widget>[
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(context.l10n.commonCancel),
      ),
      FilledButton(
        onPressed: () {
          final target = double.tryParse(_target.text.trim());
          if (target == null || _name.text.trim().isEmpty) return;
          Navigator.of(context).pop((
            _name.text.trim(),
            target,
            widget.seasons.where((s) => s.id == _season).firstOrNull,
          ));
        },
        child: Text(context.l10n.commonSave),
      ),
    ],
  );
}

// ── Financial challenges ────────────────────────────────────────────────────

/// Kotlin's `FinancialChallengesCard`.
class FinancialChallengesCard extends ConsumerStatefulWidget {
  /// Creates the card.
  const new({super.key});

  @override
  ConsumerState<FinancialChallengesCard> createState() => _ChallengesState();
}

class _ChallengesState extends ConsumerState<FinancialChallengesCard> {
  List<Map<String, dynamic>> _challenges = const <Map<String, dynamic>>[];
  Map<String, Map<String, dynamic>> _mine = const {};

  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(_load));
  }

  Future<void> _load() async {
    final familyId = ref.read(familyControllerProvider).family?.id;
    if (familyId == null) return;
    final client = ref.read(supabaseClientProvider);
    final uid = client.auth.currentUser?.id;
    try {
      final rows = await client
          .from('family_financial_challenges')
          .select()
          .eq('family_id', familyId)
          .eq('is_active', true);
      final ids = <String>[for (final r in rows) '${r['id']}'];
      final progress = ids.isEmpty || uid == null
          ? const <Map<String, dynamic>>[]
          : await client
                .from('financial_challenge_progress')
                .select()
                .inFilter('challenge_id', ids)
                .eq('user_id', uid);
      if (!mounted) return;
      setState(() {
        _challenges = rows;
        _mine = <String, Map<String, dynamic>>{
          for (final p in progress) '${p['challenge_id']}': p,
        };
      });
    } on Object catch (e) {
      debugPrint('financial challenges read failed: $e');
    }
  }

  void _say(String text) =>
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(text)));

  Future<void> _complete(Map<String, dynamic> c, double current) async {
    final l10n = context.l10n;
    final remaining = _num(c['target_amount']) - current;
    try {
      final result = await ref
          .read(supabaseClientProvider)
          .rpc<Map<String, dynamic>>(
            'zad_contribute_to_challenge',
            params: <String, dynamic>{
              'p_challenge': '${c['id']}',
              'p_amount': remaining > 0 ? remaining : 1,
            },
          );
      if (result['ok'] != true) {
        _say(switch (result['reason']) {
          'closed' => l10n.famSavErrClosed,
          'member_has_no_account' => l10n.famSavErrNoAccount,
          _ => l10n.famSavErrRecord,
        });
      } else if (_num(result['paid']) > 0) {
        _say(l10n.famSavChallengeRewardAdded);
      }
    } on Object catch (e) {
      debugPrint('contribute to challenge failed: $e');
      _say(l10n.famSavErrNet);
    }
    await _load();
  }

  /// A new challenge; with [season], one tied to the occasion: its title and
  /// badge, ending with it.
  Future<void> _create({ActiveCampaign? season}) async {
    final l10n = context.l10n;
    final familyId = ref.read(familyControllerProvider).family?.id;
    if (familyId == null) return;
    final now = ref.read(nowProvider)().toUtc();
    final c = season?.campaign;
    final result = await showDialog<(String, double, double, int)>(
      context: context,
      builder: (_) => _NewChallengeDialog(
        initialTitle: c == null
            ? ''
            : context.l10n
                  .famSavSeasonChallengeTitle('${c.eventName}', c.badge)
                  .trim(),
        initialDays: season == null
            ? 7
            : season.end
                      .difference(DateTime.utc(now.year, now.month, now.day))
                      .inDays +
                  1,
      ),
    );
    if (result == null) return;
    try {
      await addChallenge(
        ref.read(supabaseClientProvider),
        familyId: familyId,
        type: result.$4 <= 7 ? 'weekly' : 'monthly',
        title: result.$1,
        target: result.$2,
        reward: result.$3,
        start: now,
        end: now.add(Duration(days: result.$4)),
        seasonKey: c?.eventKey,
        badge: c != null && c.badge.isNotEmpty ? c.badge : null,
      );
    } on Object catch (e) {
      debugPrint('financial challenge insert failed: $e');
      // The server's guard: only an admin sets a reward.
      _say(
        '$e'.contains('only_admins_set_rewards')
            ? l10n.famSavAdminRewardOnly
            : l10n.famSavErrChallengeRecord,
      );
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final family = ref.watch(familyControllerProvider).family;
    final currency = familyCurrency(ref);
    // The occasion's challenge, offered while it runs and until one is made.
    final season = ref.watch(marketSeasonProvider);
    final seasonName = season?.campaign.eventName;
    final offerSeason =
        family != null &&
        season != null &&
        seasonName != null &&
        !_challenges.any((c) => c['season_key'] == season.campaign.eventKey);
    return _Card(
      icon: Icon(Icons.emoji_events, size: 22, color: ZadColors.ink),
      title: context.l10n.famSavChallengesTitle,
      action: family == null
          ? null
          : FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
              onPressed: () => unawaited(_create()),
              child: Text(context.l10n.famSavNewChallenge),
            ),
      children: <Widget>[
        if (offerSeason)
          _SeasonOffer(
            badge: season.campaign.badge,
            name: seasonName,
            onStart: () => unawaited(_create(season: season)),
          ),
        if (family == null)
          _Hint(context.l10n.famSavJoinFamily)
        else if (_challenges.isEmpty)
          _Hint(context.l10n.famSavNoActiveChallenges)
        else
          for (final c in _challenges)
            () {
              final mine = _mine['${c['id']}'];
              final current = _num(mine?['current_amount']);
              final target = _num(c['target_amount']);
              final done = mine?['is_completed'] == true;
              final reward = _num(c['reward_amount']);
              final badge = (c['badge'] as String?)?.trim().isEmpty ?? true
                  ? null
                  : (c['badge'] as String).trim();
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: ZadSpacing.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            '${c['title']}',
                            semanticsLabel: badge == null
                                ? null
                                : context.l10n.famSavBadgeSemantics(
                                    '${c['title']}',
                                    badge,
                                  ),
                            style: ZadType.bodyMedium.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (done)
                          Text(
                            badge == null
                                ? context.l10n.famSavFundDone
                                : context.l10n.famSavEarnedBadge(badge),
                            style: ZadType.labelSmall.copyWith(
                              color: ZadColors.green600,
                            ),
                          )
                        else
                          TextButton(
                            onPressed: () => unawaited(_complete(c, current)),
                            child: Text(context.l10n.famSavCompleteChallenge),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    _Progress(
                      fraction: current / (target < 1 ? 1 : target),
                      done: done,
                    ),
                    const SizedBox(height: ZadSpacing.xs),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            context.l10n.famSavProgress(
                              familyMoney(current, currency),
                              familyMoney(target, currency),
                            ),
                            style: ZadType.labelSmall.copyWith(
                              color: ZadColors.inkMuted,
                            ),
                          ),
                        ),
                        if (reward > 0)
                          Text(
                            context.l10n.famSavReward(
                              familyMoney(reward, currency),
                            ),
                            style: ZadType.labelSmall.copyWith(
                              color: ZadColors.inkMuted,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              );
            }(),
      ],
    );
  }
}

class _NewChallengeDialog extends StatefulWidget {
  const new({this.initialTitle = '', this.initialDays = 7});

  final String initialTitle;
  final int initialDays;

  @override
  State<_NewChallengeDialog> createState() => _NewChallengeState();
}

class _NewChallengeState extends State<_NewChallengeDialog> {
  late final TextEditingController _title = TextEditingController(
    text: widget.initialTitle,
  );
  final TextEditingController _target = TextEditingController();
  final TextEditingController _reward = TextEditingController();
  late final TextEditingController _days = TextEditingController(
    text: '${widget.initialDays < 1 ? 1 : widget.initialDays}',
  );

  @override
  void dispose() {
    _title.dispose();
    _target.dispose();
    _reward.dispose();
    _days.dispose();
    super.dispose();
  }

  InputDecoration _deco(String label) =>
      InputDecoration(labelText: label, border: const OutlineInputBorder());

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      context.l10n.famSavNewChallenge,
      style: ZadType.titleLarge.copyWith(fontWeight: FontWeight.w700),
    ),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          TextField(
            controller: _title,
            decoration: _deco(context.l10n.famSavChallengeTitleLabel),
          ),
          const SizedBox(height: ZadSpacing.md),
          TextField(
            controller: _target,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: _deco(context.l10n.famSavTargetLabel),
          ),
          const SizedBox(height: ZadSpacing.md),
          TextField(
            controller: _reward,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: _deco(context.l10n.famSavRewardLabel),
          ),
          const SizedBox(height: ZadSpacing.md),
          TextField(
            controller: _days,
            keyboardType: TextInputType.number,
            decoration: _deco(context.l10n.famSavDurationDays),
          ),
        ],
      ),
    ),
    actions: <Widget>[
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(context.l10n.commonCancel),
      ),
      FilledButton(
        onPressed: () {
          final target = double.tryParse(_target.text.trim());
          if (target == null || _title.text.trim().isEmpty) return;
          Navigator.of(context).pop((
            _title.text.trim(),
            target,
            double.tryParse(_reward.text.trim()) ?? 0,
            int.tryParse(_days.text.trim()) ?? 7,
          ));
        },
        child: Text(context.l10n.commonSave),
      ),
    ],
  );
}

/// «تحدي رمضان 🌙»: the occasion's challenge, one tap from starting.
class _SeasonOffer extends StatelessWidget {
  const new({required this.badge, required this.name, required this.onStart});

  final String badge;
  final String name;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: ZadSpacing.sm),
    child: Row(
      children: <Widget>[
        if (badge.isNotEmpty) ...<Widget>[
          Text(badge, style: ZadType.titleLarge),
          const SizedBox(width: ZadSpacing.sm),
        ],
        Expanded(
          child: Text(
            context.l10n.famSavSeasonOffer(name),
            style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
          ),
        ),
        FilledButton.tonal(
          onPressed: onStart,
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, kZadMinTapTarget),
          ),
          child: Text(context.l10n.famSavStartIt),
        ),
      ],
    ),
  );
}
