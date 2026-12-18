/// Consumes [pendingHighlightProvider] for a list screen and highlights the
/// matching row with an accessible tint that scrolls into view and fades out.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/shared/navigation/pending_highlight.dart';

/// Consumes and clears [pendingHighlightProvider] for [screens], keeping the
/// matched target active for [duration] before clearing cleanly.
class RowHighlightScope extends ConsumerStatefulWidget {
  /// Creates the scope around a screen or list body.
  const new({
    required this.screens,
    required this.child,
    this.duration = kRowHighlightDuration,
    super.key,
  });

  /// The wire names (from `AgentScreen.wireName`) this scope listens for.
  final Set<String> screens;

  /// The subtree containing [HighlightableRow] widgets.
  final Widget child;

  /// How long a matched row stays highlighted before fading back out.
  final Duration duration;

  /// The currently active highlight query inside this scope, if any.
  static String? activeTargetOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_RowHighlightData>()?.target;

  /// True when [name] (or any entry in [aliases]) matches the active target.
  static bool isHighlighted(
    BuildContext context,
    String name, {
    Iterable<String> aliases = const <String>[],
  }) {
    final target = activeTargetOf(context);
    if (target == null) return false;
    if (matchesHighlightName(name, target)) return true;
    for (final alias in aliases) {
      if (matchesHighlightName(alias, target)) return true;
    }
    return false;
  }

  @override
  ConsumerState<RowHighlightScope> createState() => _RowHighlightScopeState();
}

class _RowHighlightScopeState extends ConsumerState<RowHighlightScope> {
  String? _active;
  Timer? _clearTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _consume());
  }

  @override
  void dispose() {
    _clearTimer?.cancel();
    super.dispose();
  }

  void _consume() {
    if (!mounted) return;
    final taken = ref
        .read(pendingHighlightProvider.notifier)
        .takeAny(widget.screens);
    if (taken == null) return;
    _clearTimer?.cancel();
    setState(() => _active = taken);
    _clearTimer = Timer(widget.duration, () {
      if (mounted) setState(() => _active = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<HighlightTarget?>(pendingHighlightProvider, (_, next) {
      if (next != null && widget.screens.contains(next.screen)) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _consume());
      }
    });
    return _RowHighlightData(target: _active, child: widget.child);
  }
}

class _RowHighlightData extends InheritedWidget {
  const new({required this.target, required super.child});

  final String? target;

  @override
  bool updateShouldNotify(_RowHighlightData oldWidget) =>
      target != oldWidget.target;
}

/// Wraps a list row so it scrolls into view and shows an accessible highlight
/// tint whenever its [name] (or [aliases]) matches the active
/// [RowHighlightScope].
class HighlightableRow extends StatefulWidget {
  /// Creates a highlightable row wrapper.
  const new({
    required this.name,
    required this.child,
    this.aliases = const <String>[],
    this.radius = ZadRadii.card,
    super.key,
  });

  /// Primary display name matched against the highlight request.
  final String name;

  /// Optional extra names (e.g. member items in a grouped staple row).
  final Iterable<String> aliases;

  /// Corner radius for the highlight tint and outline.
  final double radius;

  /// The row widget.
  final Widget child;

  @override
  State<HighlightableRow> createState() => _HighlightableRowState();
}

class _HighlightableRowState extends State<HighlightableRow> {
  bool _highlighted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncHighlight();
  }

  @override
  void didUpdateWidget(covariant HighlightableRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncHighlight();
  }

  void _syncHighlight() {
    final next = RowHighlightScope.isHighlighted(
      context,
      widget.name,
      aliases: widget.aliases,
    );
    if (next && !_highlighted) {
      _scrollIntoView();
    }
    _highlighted = next;
  }

  void _scrollIntoView() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || Scrollable.maybeOf(context) == null) return;
      final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      unawaited(
        Scrollable.ensureVisible(
          context,
          duration: still ? Duration.zero : const Duration(milliseconds: 300),
          alignment: 0.3,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final radius = BorderRadius.circular(widget.radius);
    return AnimatedContainer(
      duration: still ? Duration.zero : const Duration(milliseconds: 350),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: _highlighted
            ? ZadColors.forestEmerald.withValues(alpha: 0.14)
            : Colors.transparent,
        borderRadius: radius,
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(
          color: _highlighted
              ? ZadColors.forestEmerald.withValues(alpha: 0.5)
              : Colors.transparent,
          width: 1.5,
        ),
      ),
      child: widget.child,
    );
  }
}
