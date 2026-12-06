/// «سجل زاد»: one compact page of three server reads — how often what Zad
/// remembers was confirmed, what happened after each kind of message, and the
/// videos trending in the account's country. Each section loads, fails and is
/// empty on its own.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/brain/data/track_record_remote.dart';
import 'package:zad/features/brain/domain/track_record.dart';
import 'package:zad/shared/ads/presentation/ad_slots.dart';
import 'package:zad/shared/companion/application/companion_controller.dart';
import 'package:zad/shared/companion/domain/companion_catalog.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/orb/domain/orb_occasion.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';
import 'package:zad/shared/worlds/world_card.dart';
import 'package:zad/shared/worlds/world_scaffold.dart';
import 'package:zad/shared/worlds/world_tone.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// Opens the page.
Future<void> showTrackRecord(BuildContext context) => Navigator.of(context)
    .push<void>(
      MaterialPageRoute<void>(builder: (_) => const TrackRecordScreen()),
    );

// The page has its own «try again»; a failed read says so at once.
Duration? _noRetry(int count, Object error) => null;

final FutureProvider<MemoryAccuracy?> _accuracy =
    FutureProvider.autoDispose<MemoryAccuracy?>(
      (ref) => ref.watch(trackRecordRemoteProvider).memoryAccuracy(),
      retry: _noRetry,
    );

final FutureProvider<List<KindOutcome>> _outcomes =
    FutureProvider.autoDispose<List<KindOutcome>>(
      (ref) => ref.watch(trackRecordRemoteProvider).kindOutcomes(),
      retry: _noRetry,
    );

final FutureProvider<List<WeekTrend>> _trends =
    FutureProvider.autoDispose<List<WeekTrend>>(
      (ref) => ref.watch(trackRecordRemoteProvider).weekTrends(),
      retry: _noRetry,
    );

/// The page.
class TrackRecordScreen extends ConsumerWidget {
  /// Creates the page.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ZadWorldScaffold(
        world: ZadWorld.brain,
        tone: ZadWorldTone.dark,
        eyebrow: l.trackRecordEyebrow,
        title: l.trackRecordTitle,
        stateLine: l.trackRecordState,
        stage: Center(
          child: SizedBox.square(
            dimension: 96,
            child: CompanionOrb(
              look: ref.watch(companionLookProvider) ?? const CompanionLook(),
              occasion: OrbOccasion.none,
              state: CompanionState.focused,
              animated: !MediaQuery.disableAnimationsOf(context),
            ),
          ),
        ),
        slivers: <Widget>[
          SliverPadding(
            padding: const EdgeInsets.all(ZadSpacing.gutter),
            sliver: SliverList.list(
              children: <Widget>[
                _Section<MemoryAccuracy?>(
                  title: l.trackAccuracyTitle,
                  value: ref.watch(_accuracy),
                  retry: () => ref.invalidate(_accuracy),
                  builder: _accuracyLines,
                ),
                const SizedBox(height: ZadSpacing.md),
                _Section<List<KindOutcome>>(
                  title: l.trackOutcomesTitle,
                  value: ref.watch(_outcomes),
                  retry: () => ref.invalidate(_outcomes),
                  builder: _outcomeLines,
                ),
                const SizedBox(height: ZadSpacing.md),
                _Section<List<WeekTrend>>(
                  title: l.trackTrendsTitle,
                  value: ref.watch(_trends),
                  retry: () => ref.invalidate(_trends),
                  builder: _trendLines,
                ),
                const ZadPageEndAd(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static List<Widget> _accuracyLines(BuildContext context, MemoryAccuracy? a) {
    final l = context.l10n;
    if (a == null || a.asked == 0) return <Widget>[_Muted(l.trackAccuracyNone)];
    final pct = a.yesPct;
    if (!a.enough || pct == null) {
      return <Widget>[_Muted(l.trackAccuracyFew(a.answered, a.asked))];
    }
    return <Widget>[_Line(l.trackAccuracyScore(pct, a.yes, a.answered))];
  }

  static List<Widget> _outcomeLines(
    BuildContext context,
    List<KindOutcome> rows,
  ) {
    final l = context.l10n;
    if (rows.isEmpty) return <Widget>[_Muted(l.trackOutcomesNone)];
    return <Widget>[
      for (final r in rows) ...<Widget>[
        _Line(l.trackKind(r.kind)),
        _Muted(l.trackOutcomeCounts(r.sent, r.replied, r.acted, r.dismissed)),
        const SizedBox(height: ZadSpacing.sm),
      ],
    ];
  }

  static List<Widget> _trendLines(BuildContext context, List<WeekTrend> rows) {
    final l = context.l10n;
    if (rows.isEmpty) return <Widget>[_Muted(l.trackTrendsNone)];
    return <Widget>[
      for (final t in rows)
        InkWell(
          onTap: () => unawaited(_open(context, t.url)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: ZadSpacing.xs),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _Line(t.title.isEmpty ? t.platform : t.title),
                  if (t.summary.isNotEmpty) _Muted(t.summary),
                  _Muted(l.trackTrendSource(t.platform)),
                ],
              ),
            ),
          ),
        ),
    ];
  }

  static Future<void> _open(BuildContext context, String url) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final failed = context.l10n.trackTrendOpenFailed;
    try {
      if (await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } on Object catch (e) {
      debugPrint('trend link failed: $e');
    }
    messenger?.showSnackBar(SnackBar(content: Text(failed)));
  }
}

class _Section<T> extends StatelessWidget {
  const new({
    required this.title,
    required this.value,
    required this.retry,
    required this.builder,
  });

  final String title;
  final AsyncValue<T> value;
  final VoidCallback retry;
  final List<Widget> Function(BuildContext, T) builder;

  @override
  Widget build(BuildContext context) => ZadWorldCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          title,
          style: ZadType.titleSmall.copyWith(color: ZadWorldTone.dark.ink),
        ),
        const SizedBox(height: ZadSpacing.sm),
        // A failed read must not pose as an empty one.
        ...value.when(
          loading: () => const <Widget>[LinearProgressIndicator()],
          error: (_, _) => <Widget>[
            _Muted(context.l10n.trackLoadFailed),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: retry,
                style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
                child: Text(context.l10n.stockSignalsRetry),
              ),
            ),
          ],
          data: (data) => builder(context, data),
        ),
      ],
    ),
  );
}

class _Line extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: ZadType.bodyMedium.copyWith(color: ZadWorldTone.dark.ink),
  );
}

class _Muted extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: ZadType.bodySmall.copyWith(color: ZadWorldTone.dark.inkMuted),
  );
}
