/// The analysis page's plot: money as bars, and home, health, family and Zad as
/// lanes under them, one line through all of them on the picked day. Time runs
/// left to right in Arabic too, like the app's other charts.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/intelligence/domain/analysis_view.dart';
import 'package:zad/features/intelligence/presentation/analysis/analysis_format.dart';

const double _labels = 54;
const double _barsHeight = 132;
const double _lane = 24;
const double _top = 14;
const double _lanesAt = _top + _barsHeight + 20;

/// The plot's height.
const double kAnalysisPlotHeight = _lanesAt + 4 * _lane + 2;

/// The plot.
class AnalysisPlot extends StatefulWidget {
  /// Creates it. [lit] are a finding's days; [onPick] gets null to clear.
  const new({
    required this.view,
    required this.selected,
    required this.lit,
    required this.onPick,
    required this.valueOf,
    super.key,
  });

  /// The answer.
  final AnalysisView view;

  /// The picked point.
  final int? selected;

  /// A finding's days.
  final List<DateTime>? lit;

  /// Picks, or clears with null.
  final ValueChanged<int?> onPick;

  /// A day (or the whole period) and its amount, in words.
  final String Function(int? index) valueOf;

  @override
  State<AnalysisPlot> createState() => _AnalysisPlotState();
}

class _AnalysisPlotState extends State<AnalysisPlot>
    with TickerProviderStateMixin {
  late final AnimationController _grow = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 480),
  );
  late final AnimationController _line = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  );
  bool _started = false;

  void _run(AnimationController c) {
    if (MediaQuery.disableAnimationsOf(context)) {
      c.value = 1;
    } else {
      c.forward(from: 0);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _run(_grow);
    _line.value = 1;
  }

  @override
  void didUpdateWidget(AnalysisPlot old) {
    super.didUpdateWidget(old);
    final v = widget.view;
    if (old.view.days != v.days) _run(_grow);
    if (old.selected != widget.selected && widget.selected != null) _run(_line);
  }

  @override
  void dispose() {
    _grow.dispose();
    _line.dispose();
    super.dispose();
  }

  void _pick(int? index) {
    if (index == widget.selected) return;
    unawaited(HapticFeedback.selectionClick());
    widget.onPick(index);
  }

  /// The day under [dx], or null beside the bars.
  int? _at(double dx, double width) {
    final n = widget.view.points.length;
    final i = (dx / (width - _labels) * n).floor();
    return i < 0 || i >= n ? null : i;
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final last = widget.view.points.length - 1;
    final at = widget.selected;
    final next = at == null ? 0 : math.min(at + 1, last);
    final before = at == null ? last : math.max(at - 1, 0);
    return Semantics(
      slider: true,
      label: l.anPlotLabel,
      value: widget.valueOf(at),
      increasedValue: widget.valueOf(next),
      decreasedValue: widget.valueOf(before),
      onIncrease: () => _pick(next),
      onDecrease: () => _pick(before),
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, c) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) {
              final i = _at(d.localPosition.dx, c.maxWidth);
              if (i != null) _pick(i == widget.selected ? null : i);
            },
            // Horizontal only: a vertical drag still scrolls the page.
            onHorizontalDragStart: (d) {
              final i = _at(d.localPosition.dx, c.maxWidth);
              if (i != null) _pick(i);
            },
            onHorizontalDragUpdate: (d) {
              final i = _at(d.localPosition.dx, c.maxWidth);
              if (i != null) _pick(i);
            },
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: Listenable.merge(<Listenable>[_grow, _line]),
                builder: (context, _) => CustomPaint(
                  size: Size(c.maxWidth, kAnalysisPlotHeight),
                  painter: _PlotPainter(
                    view: widget.view,
                    selected: at,
                    lit: widget.lit,
                    grow: _grow.value,
                    line: _line.value,
                    beforeLabel: l.anBeforeStart,
                    // The label column and the lanes have a fixed size.
                    scaler: MediaQuery.textScalerOf(context)
                        .clamp(maxScaleFactor: 1.3),
                    areas: <String>[
                      for (final a in AnalysisArea.values.skip(1))
                        areaName(l, a),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PlotPainter extends CustomPainter {
  new({
    required this.view,
    required this.selected,
    required this.lit,
    required this.grow,
    required this.line,
    required this.beforeLabel,
    required this.scaler,
    required this.areas,
  });

  final AnalysisView view;
  final int? selected;
  final List<DateTime>? lit;
  final double grow;
  final double line;
  final String beforeLabel;
  final TextScaler scaler;

  /// House, health, family, Zad.
  final List<String> areas;

  /// [anchor] is the share of the text left of [x]: 0, .5 or 1.
  void _text(
    Canvas canvas,
    String text,
    double x,
    double y, {
    double anchor = 1,
    double size = 12,
    String font = kZadArabicFont,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: font,
          fontSize: size,
          color: ZadWorldColors.darkInkMuted,
        ),
      ),
      textDirection: TextDirection.rtl,
      textScaler: scaler,
    )..layout();
    painter
      ..paint(
        canvas,
        Offset(x - painter.width * anchor, y - painter.height / 2),
      )
      ..dispose();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final points = view.points;
    final n = points.length;
    final width = size.width;
    final w = width - _labels;
    final step = w / n;
    final bar = math.min(18, math.max(3, step - 2)).toDouble();
    double x(int i) => i * step + (step - bar) / 2;

    final days = lit;
    bool on(int i) {
      if (days == null) return selected == null || selected == i;
      return days.any(
        (d) => !d.isBefore(points[i].day) && !d.isAfter(points[i].to),
      );
    }

    double alpha(int i) => on(i) ? 1 : 0.24;

    final picked = selected;
    if (picked != null) {
      final cx = x(picked) + bar / 2;
      final ink = Paint()
        ..color = ZadWorldColors.darkInk.withValues(alpha: 0.85)
        ..strokeWidth = 1.2;
      canvas
        ..drawLine(Offset(cx, 5), Offset(cx, 5 + (size.height - 5) * line), ink)
        ..drawCircle(
          Offset(cx, 6),
          4.5,
          Paint()..color = ZadWorldColors.darkInk,
        );
    }

    final most = points.fold<double>(
      0,
      (m, p) => math.max(m, p.spent.toDouble()),
    );
    final unit = math
        .pow(10, (math.log(math.max(most, 10)) / math.ln10).floor())
        .toDouble();
    final top =
        <int>[
          1,
          2,
          4,
          5,
          10,
        ].map((k) => k * unit).where((v) => v >= most).firstOrNull ??
        100;
    for (final g in <double>[0, top / 2, top]) {
      final y = _top + _barsHeight - g / top * _barsHeight;
      canvas.drawLine(
        Offset(0, y),
        Offset(w, y),
        Paint()..color = ZadWorldColors.darkOutline,
      );
      _text(canvas, figure(g), width, y, size: 11, font: kZadFigureFont);
    }

    final unknown = n - (view.knownDays / view.step).ceil();
    if (unknown > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, _top, unknown * step, size.height - _top),
          const Radius.circular(8),
        ),
        Paint()..color = ZadWorldColors.darkInk.withValues(alpha: 0.035),
      );
      if (unknown * step > 70) {
        _text(
          canvas,
          beforeLabel,
          unknown * step / 2,
          _top + _barsHeight * 0.27,
          anchor: 0.5,
        );
      }
    }

    for (var i = 0; i < n; i++) {
      // Left to right: each bar starts a little after the one before it.
      final at = ((grow - 0.5 * i / math.max(1, n - 1)) / 0.5).clamp(0.0, 1.0);
      final h = points[i].spent / top * _barsHeight * at;
      if (h <= 0) continue;
      final r = Radius.circular(math.min(4, math.min(bar / 2, h)));
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(x(i), _top + _barsHeight - h, bar, h),
          topLeft: r,
          topRight: r,
        ),
        Paint()..color = ZadWorldColors.areaMoney.withValues(alpha: alpha(i)),
      );
    }

    var mostItems = 1;
    var mostActs = 1;
    for (final p in points) {
      mostItems = math.max(mostItems, p.items);
      mostActs = math.max(mostActs, p.zad);
    }
    final radius = math.min(5, math.max(2.4, step / 2 - 0.8)).toDouble();
    for (var row = 0; row < 4; row++) {
      final area = AnalysisArea.values[row + 1];
      final color = areaColor(area);
      final y = _lanesAt + row * _lane + _lane / 2;
      _text(canvas, areas[row], width, y);
      canvas.drawLine(
        Offset(0, y),
        Offset(w, y),
        Paint()..color = ZadWorldColors.darkInk.withValues(alpha: 0.06),
      );
      for (var i = 0; i < n; i++) {
        final p = points[i];
        final center = Offset(x(i) + bar / 2, y);
        final fill = Paint()..color = color.withValues(alpha: alpha(i));
        if (area == AnalysisArea.health && p.due > 0 && p.taken < p.due) {
          final r = radius * 0.86;
          final ring = Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8
            ..color = color.withValues(alpha: 0.38 * alpha(i));
          canvas
            ..drawCircle(center, r, ring)
            ..drawArc(
              Rect.fromCircle(center: center, radius: r),
              -math.pi / 2,
              2 * math.pi * p.taken / p.due,
              false,
              ring
                ..strokeWidth = 2
                ..color = color.withValues(alpha: alpha(i)),
            );
          continue;
        }
        final z = switch (area) {
          AnalysisArea.house =>
            p.items > 0 ? 0.5 + 0.5 * p.items / mostItems : 0.0,
          AnalysisArea.health => p.due > 0 ? 0.5 : 0.0,
          AnalysisArea.family =>
            p.visits.isNotEmpty
                ? 1.0
                : p.tasks > 0
                ? 0.6
                : 0.0,
          _ => p.zad > 0 ? 0.5 + 0.5 * p.zad / mostActs : 0.0,
        };
        if (z > 0) canvas.drawCircle(center, radius * z, fill);
      }
    }

    for (final (i, at, anchor) in <(int, double, double)>[
      (0, 0, 0),
      (n ~/ 2, x(n ~/ 2) + bar / 2, 0.5),
      (n - 1, w, 1),
    ]) {
      _text(
        canvas,
        shortDay(i == n - 1 ? points[i].to : points[i].day),
        at,
        _top + _barsHeight + 11,
        anchor: anchor,
        size: 11,
        font: kZadFigureFont,
      );
    }
  }

  @override
  bool shouldRepaint(_PlotPainter old) =>
      old.view != view ||
      old.selected != selected ||
      old.lit != lit ||
      old.grow != grow ||
      old.line != line ||
      old.scaler != scaler ||
      old.beforeLabel != beforeLabel;
}
