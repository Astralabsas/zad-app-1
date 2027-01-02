/// The family day plan on the brain page: Zado, the options, the reason and
/// «موافق». Conflicts are free; a used-up package gets them and the ad.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/components/zad_kotlin_surfaces.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/brain/data/day_plan_card_remote.dart';
import 'package:zad/shared/brain/application/occasion_today.dart';
import 'package:zad/shared/home_plan/home_plan_remote.dart';
import 'package:zad/shared/navigation/zad_slots.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';
import 'package:zad/shared/quota/application/retry_after_ad.dart';
import 'package:zad/shared/quota/domain/ad_kind.dart';
import 'package:zad/shared/quota/presentation/ad_or_premium_actions.dart';
import 'package:zad/shared/worlds/world_card.dart';
import 'package:zad/shared/worlds/world_tone.dart';

/// The card; nothing while loading, on failure or when empty.
class DayPlanCardView extends ConsumerStatefulWidget {
  /// Creates it.
  const new({super.key});

  @override
  ConsumerState<DayPlanCardView> createState() => _State();
}

class _State extends ConsumerState<DayPlanCardView> {
  int? _picked;
  bool _busy = false;
  String? _reply;

  // Today or tomorrow; the card reloads for the chosen day.
  void _pickDay({required bool tomorrow}) {
    if (tomorrow == ref.read(dayPlanTomorrowProvider)) return;
    setState(() {
      _picked = null;
      _reply = null;
    });
    ref.read(dayPlanTomorrowProvider.notifier).tomorrow = tomorrow;
  }

  Future<void> _agree(DayPlanCard card, int index) async {
    setState(() => _busy = true);
    final r = await applyDayPlan(ref, card, index);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _reply = r.error == null ? (r.reply ?? context.l10n.dayPlanDone) : null;
    });
    if (r.error == null || r.error == 'plan_changed') {
      ref
        ..invalidate(dayPlanCardProvider)
        ..invalidate(homePlanProvider);
    }
  }

  // The reward lands seconds later (SSV): refresh until the card is open.
  Future<void> _refreshAfterAd({List<Duration> delays = adRetryDelays}) async {
    await retryAfterAd<DayPlanCard?>(
      delays: delays,
      run: () => ref.refresh(dayPlanCardProvider.future),
      refusedResult: (c) => c?.locked ?? false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final loaded = ref.watch(dayPlanCardProvider).value;
    final tomorrow = ref.watch(dayPlanTomorrowProvider);
    // Tomorrow can be empty: the switch still shows, so you can go back.
    if (loaded == null && !tomorrow) return const SizedBox.shrink();
    final card =
        loaded ??
        const DayPlanCard(day: '', conflicts: <String>[], locked: false);
    final l10n = context.l10n;
    final tone = ZadWorldTone.of(context);
    final ink = ZadType.bodyMedium.copyWith(color: tone.ink);
    final recommended = card.options.indexWhere((o) => o.recommended);
    final chosen = _picked ?? (recommended < 0 ? 0 : recommended);
    final occasion = ref.watch(occasionTodayProvider);
    return Padding(
      padding: const EdgeInsets.only(top: ZadSpacing.lg),
      child: ZadWorldCard(
        key: const ValueKey<String>('day-plan-card'),
        child: Stack(
          children: <Widget>[
            // Same season look as the home scene, night variant for this page.
            if (occasion != null)
              Positioned.fill(
                child: ZadSlots.worldSeasonLayer(dark: true, pines: false),
              ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                ZadSegmentedTabs(
                  key: const ValueKey<String>('day-plan-day'),
                  tabs: <String>[l10n.dayPlanToday, l10n.dayPlanTomorrow],
                  selectedIndex: tomorrow ? 1 : 0,
                  margin: EdgeInsets.zero,
                  onSelect: (i) => _pickDay(tomorrow: i == 1),
                ),
                if (occasion != null && !tomorrow)
                  Padding(
                    padding: const EdgeInsets.only(bottom: ZadSpacing.sm),
                    child: Text(
                      occasion.title,
                      key: const ValueKey<String>('day-plan-occasion'),
                      style: ink.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                Row(
                  children: <Widget>[
                    const CompanionOrb(size: 44, animated: false),
                    const SizedBox(width: ZadSpacing.sm),
                    Expanded(
                      child: Text(
                        tomorrow
                            ? l10n.dayPlanTitleTomorrow
                            : l10n.dayPlanTitle,
                        style: ZadType.titleMedium.copyWith(
                          fontWeight: FontWeight.w700,
                          color: tone.ink,
                        ),
                      ),
                    ),
                  ],
                ),
                for (final c in card.conflicts)
                  Padding(
                    padding: const EdgeInsets.only(top: ZadSpacing.sm),
                    child: Text(c, style: ink),
                  ),
                if (card.locked) ...<Widget>[
                  const SizedBox(height: ZadSpacing.sm),
                  Text(l10n.dayPlanLocked, style: ink),
                  const SizedBox(height: ZadSpacing.sm),
                  AdOrPremiumActions(
                    kind: AdKind.chat,
                    onEarned: _refreshAfterAd,
                  ),
                ] else if (card.hasPlan) ...<Widget>[
                  for (var i = 0; i < card.options.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(top: ZadSpacing.sm),
                      child: InkWell(
                        key: ValueKey<String>('day-plan-option-$i'),
                        onTap: card.applied
                            ? null
                            : () => setState(() => _picked = i),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Icon(
                              i == chosen
                                  ? Icons.radio_button_checked
                                  : Icons.radio_button_unchecked,
                              size: 20,
                              color: tone.ink,
                            ),
                            const SizedBox(width: ZadSpacing.sm),
                            Expanded(
                              child: Text(
                                <String>[
                                  card.options[i].label,
                                  if (card.options[i].recommended)
                                    l10n.dayPlanRecommended,
                                  if (card.options[i].detail.isNotEmpty)
                                    card.options[i].detail,
                                ].join(' · '),
                                style: ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (card.reason.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: ZadSpacing.sm),
                      child: Text(
                        card.reason,
                        key: const ValueKey<String>('day-plan-reason'),
                        style: ink,
                      ),
                    ),
                  if (_reply != null)
                    Padding(
                      padding: const EdgeInsets.only(top: ZadSpacing.sm),
                      child: Text(_reply!, style: ink),
                    ),
                  if (!card.applied && card.options.isNotEmpty) ...<Widget>[
                    const SizedBox(height: ZadSpacing.sm),
                    FilledButton(
                      key: const ValueKey<String>('day-plan-agree'),
                      onPressed: _busy ? null : () => _agree(card, chosen + 1),
                      child: Text(l10n.dayPlanAgree),
                    ),
                  ],
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
