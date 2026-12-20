/// «جدول الإقامة» under the linked homes (E29): where a child is today, the
/// next handover, proposing, approving or stopping a schedule, and handing
/// responsibility to the other home for a while. The server works out who is
/// where and who may; this only draws.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:timezone/timezone.dart' as tz;
import 'package:zad/core/data/sync/sync_failure.dart';
import 'package:zad/core/design/components/zad_field_dialog.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/core/period/market_calendar.dart';
import 'package:zad/shared/chat/application/chat_controller.dart';
import 'package:zad/shared/family/data/custody_remote.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/navigation/zad_slots.dart';
import 'package:zad/shared/worlds/world_card.dart';

/// The card. Draws nothing without an answer, or with nothing to show.
class FamilyCustodyCard extends ConsumerStatefulWidget {
  /// Creates it.
  const new({super.key});

  @override
  ConsumerState<FamilyCustodyCard> createState() => _CardState();
}

class _CardState extends ConsumerState<FamilyCustodyCard> {
  bool _busy = false;

  Future<void> _run(Future<void> Function(CustodyRemote) action) async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await action(ref.read(custodyRemoteProvider));
    } on Object catch (e) {
      final reason = e is ServerRefusal ? e.reason : null;
      messenger.showSnackBar(
        SnackBar(
          content: Text(switch (reason) {
            'stale_version' => l.custodyStale,
            'child_exists' => l.custodyChildExists,
            'not_responsible' => l.custodyDelegateNotYours,
            _ => l.custodyFailed,
          }),
        ),
      );
    }
    if (!mounted) return;
    setState(() => _busy = false);
    ref.invalidate(familyCustodyProvider);
  }

  Future<void> _propose(Custody data, [CustodyChild? child]) async {
    final from = child?.pending?.version ?? child?.active?.version;
    final draft = await showFieldDialog<_Draft>(
      context: context,
      initial: const <String>[''],
      builder: (c, fields) => _ProposeDialog(
        data: data,
        name: fields.single,
        from: from,
        isNew: child == null,
        zone: from?.timezone ?? ref.read(accountTimeZoneProvider),
      ),
    );
    if (draft == null || !mounted) return;
    await _run(
      (r) => r.propose(
        days: draft.days,
        handover: draft.handover,
        timezone: draft.timezone,
        anchor: draft.anchor,
        linkId: draft.linkId,
        child: draft.child,
        childId: child?.id,
      ),
    );
  }

  Future<void> _approve(Custody data, CustodyChild child) async {
    final id = child.pending!.version.id;
    if (!child.needsChild) {
      await _run((r) => r.confirm(id));
      return;
    }
    final l = context.l10n;
    var member = data.myChildren.firstOrNull?.id;
    final pick = await showFieldDialog<ChildPick>(
      context: context,
      initial: const <String>[''],
      builder: (c, fields) => StatefulBuilder(
        builder: (c, setState) => AlertDialog(
          scrollable: true,
          title: Text(l.custodyWaitingTheirs(child.name ?? l.custodyChild)),
          content: _ChildPicker(
            children: data.myChildren,
            member: member,
            name: fields.single,
            onMember: (id) => setState(() => member = id),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(c).pop(),
              child: Text(l.commonCancel),
            ),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: fields.single,
              builder: (c, typed, _) => FilledButton(
                onPressed: member == null && typed.text.trim().isEmpty
                    ? null
                    : () => Navigator.of(c).pop((
                        memberId: member,
                        name: member == null ? typed.text.trim() : null,
                      )),
                child: Text(l.custodyApprove),
              ),
            ),
          ],
        ),
      ),
    );
    if (pick == null || !mounted) return;
    await _run((r) => r.confirm(id, child: pick));
  }

  Future<void> _stop(CustodyChild child) async {
    final l = context.l10n;
    final sure = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(l.custodyStopAsk(child.name ?? l.custodyChild)),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: Text(l.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(c).pop(true),
            child: Text(l.custodyStop),
          ),
        ],
      ),
    );
    if (!(sure ?? false) || !mounted) return;
    await _run((r) => r.stop(child.id));
  }

  /// Picking the last day is the one tap; the offer can be withdrawn.
  Future<void> _delegate(CustodyChild child) async {
    final now = tz.TZDateTime.now(
      tz.getLocation(child.active!.version.timezone),
    );
    final today = DateTime(now.year, now.month, now.day);
    final until = await showDatePicker(
      context: context,
      helpText: context.l10n.custodyDelegateUntil,
      initialDate: today,
      firstDate: today,
      lastDate: DateTime(today.year, today.month, today.day + 400),
    );
    if (until == null || !mounted) return;
    await _run(
      (r) => r.delegate(child.id, DateFormat('yyyy-MM-dd', 'en').format(until)),
    );
  }

  /// The words go in زاد's composer; the person finishes and sends them.
  void _message(String name) {
    ref
        .read(chatPrefillProvider.notifier)
        .offer('${context.l10n.custodyMessageCoparent(name)}:');
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => ZadSlots.chatScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(familyCustodyProvider).value;
    final canPropose = data != null && data.canManage && data.links.isNotEmpty;
    if (data == null || (!canPropose && data.children.isEmpty)) {
      return const SizedBox.shrink();
    }
    final l = context.l10n;
    final muted = ZadType.bodySmall.copyWith(color: ZadColors.inkMuted);
    final style = TextButton.styleFrom(
      minimumSize: const Size(44, 44),
      foregroundColor: ZadWorldColors.family,
    );

    Widget button(String label, VoidCallback onTap) => TextButton(
      style: style,
      onPressed: _busy ? null : onTap,
      child: Text(label),
    );

    Widget row(CustodyChild child) {
      final name = child.name ?? l.custodyChild;
      final home = child.homeName;
      final active = child.active;
      final pending = child.pending;
      final delegation = child.delegation;
      return Padding(
        padding: const EdgeInsets.only(top: ZadSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (active != null) ...<Widget>[
              Text(
                active.todayOurs
                    ? l.custodyTodayOurs(name)
                    : l.custodyTodayAt(
                        name,
                        home == null
                            ? l.custodyOtherHome
                            : l.familyLinksWithName(home),
                      ),
                style: ZadType.bodyLarge,
              ),
              Text(
                active.nextOurs
                    ? l.custodyNextOurs(_when(context, active.next))
                    : l.custodyNextTheirs(_when(context, active.next)),
                style: ZadType.bodySmall,
              ),
              Text(l.custodyZone(active.version.timezone), style: muted),
            ],
            if (delegation != null) ...<Widget>[
              const SizedBox(height: ZadSpacing.xs),
              Text(
                _delegationLine(context, delegation, name),
                style: ZadType.bodyLarge,
              ),
              if (data.canManage)
                Wrap(
                  spacing: ZadSpacing.sm,
                  children: <Widget>[
                    if (delegation.pending && !delegation.mine) ...<Widget>[
                      button(
                        l.custodyDelegationAccept,
                        () => unawaited(
                          _run((r) => r.acceptDelegation(delegation.id)),
                        ),
                      ),
                      button(
                        l.custodyDelegationDecline,
                        () => unawaited(
                          _run((r) => r.declineDelegation(delegation.id)),
                        ),
                      ),
                    ] else
                      button(
                        delegation.pending
                            ? l.custodyDelegationWithdraw
                            : l.custodyDelegationEnd,
                        () => unawaited(
                          _run((r) => r.stopDelegation(delegation.id)),
                        ),
                      ),
                  ],
                ),
            ],
            if (data.canMessage && active != null)
              button(l.custodyMessageCoparent(name), () => _message(name)),
            if (child.canDelegate && active != null)
              button(l.custodyDelegate, () => unawaited(_delegate(child))),
            if (pending != null) ...<Widget>[
              const SizedBox(height: ZadSpacing.xs),
              Text(
                pending.mine
                    ? l.custodyWaitingMine
                    : l.custodyWaitingTheirs(name),
                style: ZadType.bodyLarge,
              ),
              if (pending.mine && active == null) Text(name, style: muted),
              if (active != null) Text(l.custodyOldStays, style: muted),
              ..._summary(context, pending.version),
            ],
            if (data.canManage)
              Wrap(
                spacing: ZadSpacing.sm,
                children: <Widget>[
                  if (pending != null && !pending.mine) ...<Widget>[
                    button(
                      l.custodyApprove,
                      () => unawaited(_approve(data, child)),
                    ),
                    button(
                      l.custodyDecline,
                      () =>
                          unawaited(_run((r) => r.decline(pending.version.id))),
                    ),
                  ],
                  // Before a first approval the other home only answers.
                  if (active != null || (pending?.mine ?? false)) ...<Widget>[
                    button(
                      l.custodyEdit,
                      () => unawaited(_propose(data, child)),
                    ),
                    button(l.custodyStop, () => unawaited(_stop(child))),
                  ],
                ],
              ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ZadSpacing.gutter,
        ZadSpacing.lg,
        ZadSpacing.gutter,
        0,
      ),
      child: ZadWorldCard(
        key: const ValueKey<String>('family-custody'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(l.custodyTitle, style: ZadType.titleSmall),
            Text(l.custodyNote, style: muted),
            for (final child in data.children) row(child),
            if (canPropose)
              button(l.custodyPropose, () => unawaited(_propose(data))),
          ],
        ),
      ),
    );
  }
}

String _delegationLine(BuildContext context, CustodyDelegation d, String name) {
  final l = context.l10n;
  final date = DateFormat.MMMEd(context.dateLocale)
      .format(DateTime.parse(d.until));
  if (!d.pending) {
    return d.ours
        ? l.custodyDelegatedOurs(date)
        : l.custodyDelegatedTheirs(date);
  }
  return d.mine
      ? l.custodyDelegationWaiting(date)
      : l.custodyDelegationAsk(name, date);
}

/// A wall-clock `yyyy-MM-ddTHH:mm` in the schedule's zone, as day and time.
String _when(BuildContext context, String local) {
  final at = DateTime.parse(local);
  return '${DateFormat.MMMEd(context.dateLocale).format(at)} '
      '${_time(context, TimeOfDay.fromDateTime(at))}';
}

String _time(BuildContext context, TimeOfDay time) =>
    MaterialLocalizations.of(context).formatTimeOfDay(time);

TimeOfDay _parseTime(String hhmm) => TimeOfDay(
  hour: int.parse(hhmm.substring(0, 2)),
  minute: int.parse(hhmm.substring(3, 5)),
);

String _dayLabel(BuildContext context, String days, DateTime day, int i) {
  final name = DateFormat.EEEE(context.dateLocale).format(day);
  return days[i] == 'o'
      ? context.l10n.custodyDayOurs(name)
      : context.l10n.custodyDayTheirs(name);
}

/// Day [i] of a cycle starting at [start]. In UTC so no clock change can move
/// the date.
DateTime _day(String start, int i) {
  final d = DateTime.parse(start);
  return DateTime.utc(d.year, d.month, d.day + i);
}

/// A version's days, week by week, and its handover time.
List<Widget> _summary(BuildContext context, CustodyVersion v) {
  final l = context.l10n;
  return <Widget>[
    for (var week = 0; week * 7 < v.days.length; week++) ...<Widget>[
      Text(
        l.custodyWeekOf(
          DateFormat.MMMd(context.dateLocale)
              .format(_day(v.cycleStart, week * 7)),
        ),
        style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
      ),
      Text(
        <String>[
          for (var i = week * 7; i < week * 7 + 7; i++)
            _dayLabel(context, v.days, _day(v.cycleStart, i), i),
        ].join(' · '),
        style: ZadType.bodySmall,
      ),
    ],
    Text(
      '${l.custodyHandover(_time(context, _parseTime(v.handover)))} · '
      '${l.custodyZone(v.timezone)}',
      style: ZadType.bodySmall,
    ),
  ];
}

/// A child account of this home, or a typed name.
class _ChildPicker extends StatelessWidget {
  const new({
    required this.children,
    required this.member,
    required this.name,
    required this.onMember,
  });

  final List<Named> children;
  final String? member;
  final TextEditingController name;
  final ValueChanged<String?> onMember;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (children.isNotEmpty)
          Wrap(
            spacing: ZadSpacing.sm,
            children: <Widget>[
              for (final child in children)
                ChoiceChip(
                  label: Text(child.name ?? l.custodyChild),
                  selected: member == child.id,
                  onSelected: (_) => onMember(child.id),
                ),
              ChoiceChip(
                label: Text(l.custodyChildTyped),
                selected: member == null,
                onSelected: (_) => onMember(null),
              ),
            ],
          ),
        if (member == null)
          TextField(
            controller: name,
            maxLength: 60,
            decoration: InputDecoration(labelText: l.custodyChildName),
          ),
      ],
    );
  }
}

typedef _Draft = ({
  String? linkId,
  ChildPick? child,
  String days,
  String handover,
  String timezone,
  String anchor,
});

class _ProposeDialog extends StatefulWidget {
  const new({
    required this.data,
    required this.name,
    required this.from,
    required this.isNew,
    required this.zone,
  });

  final Custody data;
  final TextEditingController name;
  final CustodyVersion? from;
  final bool isNew;
  final String zone;

  @override
  State<_ProposeDialog> createState() => _ProposeState();
}

class _ProposeState extends State<_ProposeDialog> {
  late String? _link = widget.data.links.firstOrNull?.id;
  late String? _member = widget.data.myChildren.firstOrNull?.id;
  late String _days = widget.from?.days ?? 'ooooooo';
  late TimeOfDay _handover = _parseTime(widget.from?.handover ?? '18:00');
  late String _zone = widget.zone;

  /// A change keeps the cycle's phase; a new schedule starts today.
  late final String _anchor =
      widget.from?.cycleStart ??
      DateFormat(
        'yyyy-MM-dd',
        'en',
      ).format(tz.TZDateTime.now(tz.getLocation(widget.zone)));

  void _length(int length) => setState(() {
    _days = length == 7 ? _days.substring(0, 7) : _days + _days;
  });

  void _flip(int i) => setState(() {
    _days = _days.replaceRange(i, i + 1, _days[i] == 'o' ? 't' : 'o');
  });

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _handover,
    );
    if (picked != null && mounted) setState(() => _handover = picked);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final mixed = _days.contains('o') && _days.contains('t');
    String two(int n) => n.toString().padLeft(2, '0');
    return AlertDialog(
      scrollable: true,
      title: Text(widget.isNew ? l.custodyPropose : l.custodyEdit),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (widget.isNew) ...<Widget>[
            if (widget.data.links.length > 1)
              DropdownButtonFormField<String>(
                initialValue: _link,
                isExpanded: true,
                decoration: InputDecoration(labelText: l.custodyWhichHome),
                items: <DropdownMenuItem<String>>[
                  for (final link in widget.data.links)
                    DropdownMenuItem<String>(
                      value: link.id,
                      child: Text(
                        link.name == null
                            ? l.familyLinksOtherHome
                            : l.familyLinksWithName(link.name!),
                      ),
                    ),
                ],
                onChanged: (id) => setState(() => _link = id),
              ),
            _ChildPicker(
              children: widget.data.myChildren,
              member: _member,
              name: widget.name,
              onMember: (id) => setState(() => _member = id),
            ),
          ],
          Wrap(
            spacing: ZadSpacing.sm,
            children: <Widget>[
              for (final (length, label) in <(int, String)>[
                (7, l.custodyWeek),
                (14, l.custodyTwoWeeks),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: _days.length == length,
                  onSelected: (on) {
                    if (on && _days.length != length) _length(length);
                  },
                ),
            ],
          ),
          Text(l.custodyDaysHint, style: ZadType.bodySmall),
          for (var week = 0; week * 7 < _days.length; week++) ...<Widget>[
            const SizedBox(height: ZadSpacing.sm),
            Text(
              l.custodyWeekOf(
                DateFormat.MMMd(context.dateLocale)
                    .format(_day(_anchor, week * 7)),
              ),
              style: ZadType.titleSmall,
            ),
            Wrap(
              spacing: ZadSpacing.sm,
              children: <Widget>[
                for (var i = week * 7; i < week * 7 + 7; i++)
                  FilterChip(
                    key: ValueKey<String>('custody-day-$i'),
                    label: Text(_dayLabel(context, _days, _day(_anchor, i), i)),
                    selected: _days[i] == 'o',
                    onSelected: (_) => _flip(i),
                  ),
              ],
            ),
          ],
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
            onPressed: () => unawaited(_pickTime()),
            child: Text(l.custodyHandover(_time(context, _handover))),
          ),
          DropdownButtonFormField<String>(
            initialValue: _zone,
            isExpanded: true,
            decoration: InputDecoration(labelText: l.custodyTimezone),
            items: <DropdownMenuItem<String>>[
              for (final zone in <String>{widget.zone, ...marketTimeZones})
                DropdownMenuItem<String>(
                  value: zone,
                  child: Text(zone, textDirection: TextDirection.ltr),
                ),
            ],
            onChanged: (zone) => setState(() => _zone = zone ?? _zone),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.commonCancel),
        ),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: widget.name,
          builder: (c, typed, _) {
            final named =
                !widget.isNew ||
                _member != null ||
                typed.text.trim().isNotEmpty;
            return FilledButton(
              onPressed: !mixed || !named
                  ? null
                  : () => Navigator.of(c).pop((
                      linkId: widget.isNew ? _link : null,
                      child: widget.isNew
                          ? (
                              memberId: _member,
                              name: _member == null ? typed.text.trim() : null,
                            )
                          : null,
                      days: _days,
                      handover:
                          '${two(_handover.hour)}:${two(_handover.minute)}',
                      timezone: _zone,
                      anchor: _anchor,
                    )),
              child: Text(l.custodySend),
            );
          },
        ),
      ],
    );
  }
}
