/// «مجلس العيلة»: a small question put to the home, each member saying
/// «عايزه / عادي / مش مناسب» on every option, and the server settling it. The
/// server decides who may open, veto, settle or rate, and never says who voted
/// what; this only draws.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/sync/sync_failure.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/family/data/council_remote.dart';
import 'package:zad/shared/worlds/world_card.dart';

const int _maxOptions = 6;
const List<int> _hourChoices = <int>[24, 48, 168];

/// The card. Draws nothing unless the council is on and this member is in a
/// family.
class FamilyCouncilCard extends ConsumerStatefulWidget {
  /// Creates it.
  const new({this.generalOnly = false, super.key});

  /// Kids mode: no money or health questions, the rest as usual.
  final bool generalOnly;

  @override
  ConsumerState<FamilyCouncilCard> createState() => _CardState();
}

class _CardState extends ConsumerState<FamilyCouncilCard> {
  bool _busy = false;

  String _message(Object e) {
    final l = context.l10n;
    final reason = e is ServerRefusal ? e.reason : null;
    return switch (reason) {
      'need_votes' =>
        e is CouncilRefusal && e.have != null && e.need != null
            ? l.councilNeedVotes(e.have!, e.need!)
            : l.councilNeedVotesPlain,
      'tie' => l.councilTie,
      'no_agreement' => l.councilNoAgreement,
      'not_allowed' => l.councilNotAllowed,
      'closed' => l.councilClosed,
      'minor_veto' => l.councilMinorVeto,
      'too_many_open' => l.councilTooMany,
      'bad_topic' => l.councilBadTopic,
      'bad_options' => l.councilBadOptions,
      'minor_not_allowed' => l.councilMinorNotAllowed,
      _ => l.councilFailed,
    };
  }

  /// One action at a time; the answer is refetched whatever happened.
  Future<void> _run(Future<void> Function(CouncilRemote) action) async {
    if (_busy) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await action(ref.read(councilRemoteProvider));
    } on Object catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(_message(e))));
    }
    if (!mounted) return;
    setState(() => _busy = false);
    ref.invalidate(familyCouncilProvider);
  }

  Future<void> _open(CouncilState state) async {
    final opened = await showDialog<bool>(
      context: context,
      builder: (_) => _OpenDialog(
        protected: state.canOpenProtected && !widget.generalOnly,
        submit: (draft) async {
          try {
            await ref
                .read(councilRemoteProvider)
                .open(
                  topic: draft.topic,
                  domain: draft.domain,
                  options: draft.options,
                  hours: draft.hours,
                );
            return null;
          } on Object catch (e) {
            return _message(e);
          }
        },
      ),
    );
    if (opened ?? false) ref.invalidate(familyCouncilProvider);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(familyCouncilProvider).value;
    if (state == null || !state.enabled || !state.inFamily) {
      return const SizedBox.shrink();
    }
    final l = context.l10n;
    final sessions = <CouncilSession>[
      for (final s in state.sessions)
        if (!widget.generalOnly || s.domain == 'general') s,
    ];
    final open = <CouncilSession>[
      for (final s in sessions)
        if (s.status == 'open') s,
    ];
    final done = <CouncilSession>[
      for (final s in sessions)
        if (s.status != 'open') s,
    ].take(3);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ZadSpacing.gutter,
        ZadSpacing.lg,
        ZadSpacing.gutter,
        0,
      ),
      child: ZadWorldCard(
        key: const ValueKey<String>('family-council'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Semantics(
              header: true,
              child: Text(l.councilTitle, style: ZadType.titleSmall),
            ),
            Text(
              l.councilNote,
              style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
            ),
            const SizedBox(height: ZadSpacing.xs),
            TextButton(
              key: const ValueKey<String>('council-open'),
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 48),
                foregroundColor: ZadWorldColors.family,
              ),
              onPressed: _busy ? null : () => unawaited(_open(state)),
              child: Text(l.councilOpen),
            ),
            if (sessions.isEmpty)
              Text(
                l.councilEmpty,
                style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
              ),
            for (final s in open)
              _OpenSession(
                key: ValueKey<String>('council-${s.id}'),
                session: s,
                busy: _busy,
                onVote: (option, score, {required veto}) => unawaited(
                  _run((r) => r.vote(s.id, option, score: score, veto: veto)),
                ),
                onResolve: () => unawaited(_run((r) => r.resolve(s.id))),
              ),
            for (final s in done)
              _DoneSession(
                key: ValueKey<String>('council-${s.id}'),
                session: s,
                busy: _busy,
                onRate: ({required worked}) =>
                    unawaited(_run((r) => r.outcome(s.id, worked: worked))),
              ),
          ],
        ),
      ),
    );
  }
}

String _left(BuildContext context, DateTime? closesAt) {
  final l = context.l10n;
  if (closesAt == null) return '';
  final left = closesAt.difference(DateTime.now());
  if (left <= Duration.zero) return l.councilTimeUp;
  if (left.inHours >= 48) return l.councilLeftDays(left.inDays);
  if (left.inMinutes >= 60) return l.councilLeftHours(left.inHours);
  return l.councilLeftMinutes(left.inMinutes.clamp(1, 59));
}

class _OpenSession extends StatelessWidget {
  const new({
    required this.session,
    required this.busy,
    required this.onVote,
    required this.onResolve,
    super.key,
  });

  final CouncilSession session;
  final bool busy;
  final void Function(String option, int score, {required bool veto}) onVote;
  final VoidCallback onResolve;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final muted = ZadType.bodySmall.copyWith(color: ZadColors.inkMuted);
    final left = _left(context, session.closesAt);
    return Padding(
      padding: const EdgeInsets.only(top: ZadSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(session.topic, style: ZadType.bodyLarge),
          Text(
            <String>[
              if (left.isNotEmpty) left,
              l.councilVoted(session.voted, session.members),
            ].join(' · '),
            style: muted,
          ),
          for (final option in session.options)
            _OptionRow(
              option: option,
              vote: session.myVotes[option],
              canVeto: session.canVeto,
              busy: busy,
              onVote: (score, {required veto}) =>
                  onVote(option, score, veto: veto),
            ),
          if (session.canResolve)
            Padding(
              padding: const EdgeInsets.only(top: ZadSpacing.sm),
              child: FilledButton(
                key: ValueKey<String>('council-resolve-${session.id}'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  backgroundColor: ZadWorldColors.family,
                ),
                onPressed: busy ? null : onResolve,
                child: Text(l.councilResolve),
              ),
            ),
        ],
      ),
    );
  }
}

class _OptionRow extends StatelessWidget {
  const new({
    required this.option,
    required this.vote,
    required this.canVeto,
    required this.busy,
    required this.onVote,
  });

  final String option;
  final CouncilVote? vote;
  final bool canVeto;
  final bool busy;
  final void Function(int score, {required bool veto}) onVote;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final choices = <(int, String)>[
      (1, l.councilWant),
      (0, l.councilOkay),
      (-1, l.councilNo),
    ];
    final vetoed = vote?.veto ?? false;
    return Padding(
      padding: const EdgeInsets.only(top: ZadSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(child: Text(option, style: ZadType.titleSmall)),
              if (canVeto)
                PopupMenuButton<bool>(
                  key: ValueKey<String>('council-more-$option'),
                  tooltip: l.councilMoreFor(option),
                  enabled: !busy,
                  constraints: const BoxConstraints(minWidth: 48),
                  onSelected: (veto) =>
                      onVote(veto ? -1 : (vote?.score ?? -1), veto: veto),
                  itemBuilder: (_) => <PopupMenuEntry<bool>>[
                    PopupMenuItem<bool>(
                      value: !vetoed,
                      child: Text(vetoed ? l.councilVetoClear : l.councilVeto),
                    ),
                  ],
                ),
            ],
          ),
          Wrap(
            spacing: ZadSpacing.sm,
            runSpacing: ZadSpacing.sm,
            children: <Widget>[
              for (final (score, label) in choices)
                _Choice(
                  key: ValueKey<String>('council-vote-$option-$score'),
                  label: label,
                  semantics: l.councilChoiceSemantics(option, label),
                  selected: vote != null && vote!.score == score && !vetoed,
                  onTap: busy ? null : () => onVote(score, veto: false),
                ),
            ],
          ),
          if (vetoed)
            Padding(
              padding: const EdgeInsets.only(top: ZadSpacing.xs),
              child: Text(
                l.councilVeto,
                style: ZadType.bodySmall.copyWith(
                  color: ZadColors.terracottaRust,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const new({
    required this.label,
    required this.semantics,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final String semantics;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    enabled: onTap != null,
    label: semantics,
    excludeSemantics: true,
    onTap: onTap,
    child: Material(
      color: selected ? ZadWorldColors.family : Colors.transparent,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? ZadWorldColors.family : ZadColors.outline,
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 72),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: ZadSpacing.lg,
              vertical: ZadSpacing.sm,
            ),
            child: Center(
              widthFactor: 1,
              child: Text(
                label,
                style: ZadType.labelLarge.copyWith(
                  color: selected ? Colors.white : ZadColors.ink,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _DoneSession extends StatelessWidget {
  const new({
    required this.session,
    required this.busy,
    required this.onRate,
    super.key,
  });

  final CouncilSession session;
  final bool busy;
  final void Function({required bool worked}) onRate;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final muted = ZadType.bodySmall.copyWith(color: ZadColors.inkMuted);
    final decision = session.decision;
    return Padding(
      padding: const EdgeInsets.only(top: ZadSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(session.topic, style: ZadType.bodyLarge),
          Text(
            session.status == 'cancelled'
                ? l.councilCancelled
                : decision == null
                ? l.councilNoDecision
                : l.councilDecided(decision),
            style: ZadType.titleSmall,
          ),
          // Only a plain family choice gives priority; money and health do not.
          if (session.iGaveWay && session.domain == 'general')
            Text(l.councilGaveWay, style: muted),
          if (session.canRate) ...<Widget>[
            Text(l.councilRateAsk, style: muted),
            Wrap(
              spacing: ZadSpacing.sm,
              runSpacing: ZadSpacing.sm,
              children: <Widget>[
                _Choice(
                  key: ValueKey<String>('council-rate-yes-${session.id}'),
                  label: l.councilRateYes,
                  semantics: l.councilRateYes,
                  selected: false,
                  onTap: busy ? null : () => onRate(worked: true),
                ),
                _Choice(
                  key: ValueKey<String>('council-rate-no-${session.id}'),
                  label: l.councilRateNo,
                  semantics: l.councilRateNo,
                  selected: false,
                  onTap: busy ? null : () => onRate(worked: false),
                ),
              ],
            ),
          ] else if (session.outcome != null)
            Text(
              session.outcome == 'worked'
                  ? l.councilRatedYes
                  : l.councilRatedNo,
              style: muted,
            ),
        ],
      ),
    );
  }
}

typedef _Draft = ({
  String topic,
  String domain,
  List<String> options,
  int hours,
});

/// Owns its own typing, so a refusal leaves everything that was typed in
/// place and says why under it.
class _OpenDialog extends StatefulWidget {
  const new({required this.protected, required this.submit});

  final bool protected;
  final Future<String?> Function(_Draft draft) submit;

  @override
  State<_OpenDialog> createState() => _OpenDialogState();
}

class _OpenDialogState extends State<_OpenDialog> {
  final TextEditingController _topic = TextEditingController();
  final List<TextEditingController> _options = <TextEditingController>[
    TextEditingController(),
    TextEditingController(),
  ];
  String _domain = 'general';
  int _hours = 48;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _topic.dispose();
    for (final c in _options) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _send() async {
    if (_busy) return;
    final l = context.l10n;
    final options = <String>{
      for (final c in _options)
        if (c.text.trim().isNotEmpty) c.text.trim(),
    }.toList();
    final topic = _topic.text.trim();
    if (topic.length < 2) {
      setState(() => _error = l.councilBadTopic);
      return;
    }
    if (options.length < 2) {
      setState(() => _error = l.councilBadOptions);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await widget.submit((
      topic: topic,
      domain: _domain,
      options: options,
      hours: _hours,
    ));
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final domains = <(String, String)>[
      ('general', l.councilDomainGeneral),
      if (widget.protected) ...<(String, String)>[
        ('money', l.councilDomainMoney),
        ('health', l.councilDomainHealth),
      ],
    ];
    return AlertDialog(
      scrollable: true,
      title: Text(l.councilOpen),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          TextField(
            key: const ValueKey<String>('council-topic'),
            controller: _topic,
            maxLength: 200,
            decoration: InputDecoration(
              labelText: l.councilTopicLabel,
              hintText: l.councilTopicHint,
            ),
          ),
          for (var i = 0; i < _options.length; i++)
            TextField(
              key: ValueKey<String>('council-option-$i'),
              controller: _options[i],
              maxLength: 80,
              decoration: InputDecoration(
                labelText: l.councilOptionLabel(i + 1),
              ),
            ),
          if (_options.length < _maxOptions)
            TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: _busy
                  ? null
                  : () => setState(() => _options.add(TextEditingController())),
              child: Text(l.councilAddOption),
            ),
          if (domains.length > 1) ...<Widget>[
            Text(l.councilDomainLabel, style: ZadType.labelLarge),
            Wrap(
              spacing: ZadSpacing.sm,
              children: <Widget>[
                for (final (value, label) in domains)
                  ChoiceChip(
                    label: Text(label),
                    selected: _domain == value,
                    onSelected: _busy
                        ? null
                        : (_) => setState(() => _domain = value),
                  ),
              ],
            ),
          ],
          const SizedBox(height: ZadSpacing.sm),
          Text(l.councilDurationLabel, style: ZadType.labelLarge),
          Wrap(
            spacing: ZadSpacing.sm,
            children: <Widget>[
              for (final h in _hourChoices)
                ChoiceChip(
                  label: Text(l.councilDurationHours(h)),
                  selected: _hours == h,
                  onSelected: _busy ? null : (_) => setState(() => _hours = h),
                ),
            ],
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: ZadSpacing.sm),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  _error!,
                  style: ZadType.bodySmall.copyWith(
                    color: ZadColors.terracottaRust,
                  ),
                ),
              ),
            ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: Text(l.commonCancel),
        ),
        FilledButton(
          key: const ValueKey<String>('council-send'),
          onPressed: _busy ? null : () => unawaited(_send()),
          child: Text(l.councilOpenAction),
        ),
      ],
    );
  }
}
