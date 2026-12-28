/// معمل زاد (E27d): three experiments on the customer's real data, in the
/// brain's own dark world. Every number is the server's: the resilience
/// projection and the cheapest basket (`brain_lab`), and the chore split
/// (`chore_plan`, applied through the server and undoable from the brain page).
/// Nothing here moves money; the lab only calculates, and the only write (the
/// chore split) is the customer's tap.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/design/tokens/zad_palette.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/core/money/money.dart';
import 'package:zad/features/brain/data/brain_lab_remote.dart';
import 'package:zad/features/brain/data/brain_week_remote.dart';
import 'package:zad/features/brain/domain/brain_lab.dart';
import 'package:zad/shared/companion/application/companion_controller.dart';
import 'package:zad/shared/companion/domain/companion_catalog.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/domain/family_life.dart';
import 'package:zad/shared/market/domain/market.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/orb/domain/orb_occasion.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';
import 'package:zad/shared/worlds/world_card.dart';
import 'package:zad/shared/worlds/world_scaffold.dart';
import 'package:zad/shared/worlds/world_tone.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// Opens the lab.
Future<void> showBrainLab(BuildContext context) => Navigator.of(
  context,
).push<void>(MaterialPageRoute<void>(builder: (_) => const BrainLabScreen()));

/// The lab.
class BrainLabScreen extends ConsumerWidget {
  /// Creates the lab.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final look = ref.watch(companionLookProvider) ?? const CompanionLook();
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ZadWorldScaffold(
        world: ZadWorld.brain,
        tone: ZadWorldTone.dark,
        eyebrow: l.brainLabEyebrow,
        title: l.brainLabCardTitle,
        stateLine: l.brainLabState,
        stage: Padding(
          padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.gutter),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(ZadRadii.cardLarge),
            child: DecoratedBox(
              decoration: const BoxDecoration(color: ZadPalette.sciFiBg),
              child: SizedBox(
                height: 150,
                child: Center(
                  child: SizedBox.square(
                    dimension: 96,
                    child: CompanionOrb(
                      look: look,
                      occasion: OrbOccasion.none,
                      state: CompanionState.focused,
                      animated: !MediaQuery.disableAnimationsOf(context),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        slivers: <Widget>[
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              ZadSpacing.gutter,
              ZadSpacing.lg,
              ZadSpacing.gutter,
              0,
            ),
            sliver: SliverList.separated(
              itemCount: 3,
              separatorBuilder: (_, _) => const SizedBox(height: ZadSpacing.md),
              itemBuilder: (context, i) => switch (i) {
                0 => const _ResilienceCard(),
                1 => const _BasketCard(),
                _ => const _ChoreCard(),
              },
            ),
          ),
        ],
      ),
    );
  }
}

String _money(double v, String currency) =>
    '${formatMoney(v, currency)} $currency'.trim();

/// What a card is showing.
enum _Phase { idle, loading, done, failed, notAllowed }

bool _isForbidden(Object e) => e is FunctionException && e.status == 403;

class _Header extends StatelessWidget {
  const new({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    const tone = ZadWorldTone.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(title, style: ZadType.titleSmall.copyWith(color: tone.ink)),
        const SizedBox(height: ZadSpacing.xs),
        Text(body, style: ZadType.bodySmall.copyWith(color: tone.inkMuted)),
        const SizedBox(height: ZadSpacing.md),
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const new(this.title, [this.body]);

  final String title;
  final String? body;

  @override
  Widget build(BuildContext context) {
    const tone = ZadWorldTone.dark;
    return Padding(
      padding: const EdgeInsets.only(top: ZadSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(title, style: ZadType.titleSmall.copyWith(color: tone.ink)),
          if (body != null) ...<Widget>[
            const SizedBox(height: ZadSpacing.xs),
            Text(
              body!,
              style: ZadType.bodySmall.copyWith(color: tone.inkMuted),
            ),
          ],
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: ZadSpacing.xs),
    child: Text(
      text,
      style: ZadType.bodySmall.copyWith(color: ZadWorldTone.dark.ink),
    ),
  );
}

class _RunButton extends StatelessWidget {
  const new({required this.label, required this.onPressed, this.busy = false});

  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: FilledButton(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 44),
        backgroundColor: ZadWorldColors.darkGlow,
        foregroundColor: ZadPalette.sciFiBg,
      ),
      onPressed: busy ? null : onPressed,
      child: busy
          ? const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Text(label),
    ),
  );
}

List<Widget> _failure(ZadL10n l, _Phase phase) => switch (phase) {
  _Phase.notAllowed => <Widget>[
    _Note(l.brainLabNotAllowedTitle, l.brainLabNotAllowedBody),
  ],
  _Phase.failed => <Widget>[_Note(l.brainLabFailedTitle, l.brainLabFailedBody)],
  _ => const <Widget>[],
};

// ── resilience ──────────────────────────────────────────────────────────────

class _ResilienceCard extends ConsumerStatefulWidget {
  const new();

  @override
  ConsumerState<_ResilienceCard> createState() => _ResilienceCardState();
}

class _ResilienceCardState extends ConsumerState<_ResilienceCard> {
  final TextEditingController _once = TextEditingController();
  final TextEditingController _monthly = TextEditingController();
  _Phase _phase = _Phase.idle;
  ResilienceResult? _result;
  bool _needAmount = false;

  @override
  void dispose() {
    _once.dispose();
    _monthly.dispose();
    super.dispose();
  }

  double _amount(TextEditingController c) =>
      double.tryParse(
        c.text.trim().replaceAll(',', '.').replaceAll('٫', '.'), // l10n: data
      ) ??
      0;

  Future<void> _run() async {
    final once = _amount(_once);
    final monthly = _amount(_monthly);
    if (once <= 0 && monthly <= 0) {
      setState(() => _needAmount = true);
      return;
    }
    setState(() {
      _needAmount = false;
      _phase = _Phase.loading;
    });
    try {
      final result = await ref
          .read(brainLabRemoteProvider)
          .resilience(oneTimeCost: once, monthlyCost: monthly);
      if (!mounted) return;
      setState(() {
        _result = result;
        _phase = _Phase.done;
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(
        () => _phase = _isForbidden(e) ? _Phase.notAllowed : _Phase.failed,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    const tone = ZadWorldTone.dark;
    final result = _result;
    return ZadWorldCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _Header(title: l.brainLabResTitle, body: l.brainLabResBody),
          _Field(controller: _once, label: l.brainLabResOneTime),
          const SizedBox(height: ZadSpacing.sm),
          _Field(controller: _monthly, label: l.brainLabResMonthly),
          const SizedBox(height: ZadSpacing.md),
          _RunButton(
            label: l.brainLabResRun,
            busy: _phase == _Phase.loading,
            onPressed: () => unawaited(_run()),
          ),
          if (_needAmount) _Note(l.brainLabResNeedAmount),
          ..._failure(l, _phase),
          if (_phase == _Phase.done && result != null)
            ..._resultRows(l, result, tone),
        ],
      ),
    );
  }

  List<Widget> _resultRows(ZadL10n l, ResilienceResult r, ZadWorldTone tone) {
    if (r.empty == 'no_history') {
      return <Widget>[
        _Note(l.brainLabResNoHistoryTitle, l.brainLabResNoHistoryBody),
      ];
    }
    if (r.empty != null || r.verdict.isEmpty) {
      return <Widget>[_Note(l.brainLabFailedTitle, l.brainLabFailedBody)];
    }
    final cur = currencyLabel(
      r.currency,
      arabic: l.localeName.startsWith('ar'),
    );
    String amt(num v) => _money(v.toDouble(), cur);
    return <Widget>[
      _Note(switch (r.verdict) {
        'affordable' => l.brainLabVerdictAffordable,
        'tight' => l.brainLabVerdictTight,
        _ => l.brainLabVerdictNot,
      }),
      if (r.thisMonthVerdict != null)
        _Line(switch (r.thisMonthVerdict) {
          'fits' => l.brainLabResFits,
          'noticeable' => l.brainLabResNoticeable,
          'heavy' => l.brainLabResHeavy,
          _ => l.brainLabResOver,
        }),
      if (r.firstNegativeMonth != null)
        _Line(l.brainLabResFirstNegative(r.firstNegativeMonth!)),
      if (r.lowestMonth != null && r.lowestBalance != null)
        _Line(l.brainLabResLowest(amt(r.lowestBalance!), r.lowestMonth!)),
      if (r.paybackMonths != null)
        _Line(l.brainLabResPayback(r.paybackMonths!)),
      if (r.dailyCutNeeded != null)
        _Line(l.brainLabResDailyCut(amt(r.dailyCutNeeded!))),
      if (r.confidenceLow) _Line(l.brainLabResLowHistory),
    ];
  }
}

class _Field extends StatelessWidget {
  const new({required this.controller, required this.label});

  final TextEditingController controller;
  final String label;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    style: ZadType.bodyMedium.copyWith(color: ZadWorldTone.dark.ink),
    decoration: InputDecoration(
      labelText: label,
      labelStyle: ZadType.bodySmall.copyWith(color: ZadWorldTone.dark.inkMuted),
      constraints: const BoxConstraints(minHeight: 48),
    ),
  );
}

// ── basket ──────────────────────────────────────────────────────────────────

class _BasketCard extends ConsumerStatefulWidget {
  const new();

  @override
  ConsumerState<_BasketCard> createState() => _BasketCardState();
}

class _BasketCardState extends ConsumerState<_BasketCard> {
  _Phase _phase = _Phase.idle;
  BasketResult? _result;

  Future<void> _run() async {
    setState(() => _phase = _Phase.loading);
    try {
      final result = await ref.read(brainLabRemoteProvider).basket();
      if (!mounted) return;
      setState(() {
        _result = result;
        _phase = _Phase.done;
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(
        () => _phase = _isForbidden(e) ? _Phase.notAllowed : _Phase.failed,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final r = _result;
    return ZadWorldCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _Header(title: l.brainLabBasketTitle, body: l.brainLabBasketBody),
          _RunButton(
            label: l.brainLabBasketRun,
            busy: _phase == _Phase.loading,
            onPressed: () => unawaited(_run()),
          ),
          ..._failure(l, _phase),
          if (_phase == _Phase.done && r != null) ..._rows(l, r),
        ],
      ),
    );
  }

  List<Widget> _rows(ZadL10n l, BasketResult r) {
    if (r.empty == 'no_list') {
      return <Widget>[
        _Note(l.brainLabBasketEmptyTitle, l.brainLabBasketEmptyBody),
      ];
    }
    if (r.lines.isEmpty) {
      return <Widget>[
        _Note(l.brainLabBasketNoPricesTitle, l.brainLabBasketNoPricesBody),
      ];
    }
    final cur = currencyLabel(
      r.currency,
      arabic: l.localeName.startsWith('ar'),
    );
    return <Widget>[
      const SizedBox(height: ZadSpacing.sm),
      for (final store in r.stores) ...<Widget>[
        _Note(store),
        for (final line in r.lines.where((x) => x.store == store))
          _Line(
            l.brainLabBasketLine(line.item, line.qty, _money(line.cost, cur)),
          ),
      ],
      const SizedBox(height: ZadSpacing.sm),
      _Note(l.brainLabBasketTotal(_money(r.total, cur))),
      if (r.unavailable.isNotEmpty)
        _Line(
          l.brainLabBasketUnavailable(r.unavailable.join('، ')), // l10n: data
        ), // l10n: data
      if (r.thinData) _Line(l.brainLabBasketThin),
    ];
  }
}

// ── chores ──────────────────────────────────────────────────────────────────

class _ChoreCard extends ConsumerStatefulWidget {
  const new();

  @override
  ConsumerState<_ChoreCard> createState() => _ChoreCardState();
}

class _ChoreCardState extends ConsumerState<_ChoreCard> {
  _Phase _phase = _Phase.idle;
  ChorePlan? _plan;
  bool _applying = false;
  bool _applied = false;
  String? _applyError;
  bool _noFamily = false;
  ProviderSubscription<FamilyLifeView>? _keep;

  @override
  void dispose() {
    _keep?.close();
    super.dispose();
  }

  Future<void> _propose() async {
    // The family's controller lives only while something listens (it is the
    // family screen's); hold it for the split and its apply.
    _keep ??= ref.listenManual(familyLifeControllerProvider, (_, _) {});
    setState(() {
      _phase = _Phase.loading;
      _applied = false;
      _applyError = null;
      _noFamily = false;
    });
    final plan = await ref
        .read(familyLifeControllerProvider.notifier)
        .planChores();
    if (!mounted) return;
    setState(() {
      _plan = plan;
      _noFamily = plan == null;
      _phase = plan == null ? _Phase.idle : _Phase.done;
    });
  }

  Future<void> _apply(ChorePlan plan) async {
    final beforeSerial = ref.read(familyLifeControllerProvider).noticeSerial;
    setState(() {
      _applying = true;
      _applyError = null;
    });
    final ok = await ref
        .read(familyLifeControllerProvider.notifier)
        .applyChorePlan(plan);
    if (!mounted) return;
    final life = ref.read(familyLifeControllerProvider);
    final notice = life.noticeSerial != beforeSerial ? life.notice : null;
    setState(() {
      _applying = false;
      _applied = ok;
      _applyError = ok ? null : (notice ?? context.l10n.chorePlanNotApplied);
    });
    // The decisions card above lists what was just applied, with its undo.
    if (ok) ref.invalidate(brainWeekProvider);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final plan = _plan;
    final isAdmin = ref.watch(
      familyControllerProvider.select((v) => v.isAdmin),
    );
    return ZadWorldCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _Header(title: l.brainLabChoreTitle, body: l.brainLabChoreBody),
          _RunButton(
            label: l.brainLabChoreRun,
            busy: _phase == _Phase.loading,
            onPressed: () => unawaited(_propose()),
          ),
          if (_noFamily) _Note(l.brainLabChoreNoFamily),
          if (_phase == _Phase.done && plan != null) ...<Widget>[
            if (plan.lines.isEmpty)
              _Note(l.chorePlanEmptyTitle, l.chorePlanEmptyMessage)
            else ...<Widget>[
              const SizedBox(height: ZadSpacing.sm),
              for (final line in plan.lines)
                _Line(
                  '${line.title}: ${line.memberName} '
                  '(${l.choreMinutesValue(line.minutes)})',
                ),
              if (plan.unassigned.isNotEmpty)
                _Line(
                  l.choreNoTimeFor(plan.unassigned.join('، ')), // l10n: data
                ), // l10n: data
              if (_applied) ...<Widget>[
                const SizedBox(height: ZadSpacing.md),
                _Note(l.brainLabChoreApplied),
              ] else if (isAdmin) ...<Widget>[
                const SizedBox(height: ZadSpacing.md),
                _RunButton(
                  label: l.brainLabChoreApply,
                  busy: _applying,
                  onPressed: () => unawaited(_apply(plan)),
                ),
                if (_applyError case final error?) _Note(error),
              ],
            ],
          ],
        ],
      ),
    );
  }
}
