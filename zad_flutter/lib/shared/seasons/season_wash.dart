/// A faint wash of the season's colours over the whole app, and nothing on a
/// day outside the window or when the customer turned it off.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/shared/seasons/season_controller.dart';
import 'package:zad/shared/seasons/season_theme.dart';

/// Colours of each season: (start, end).
(Color, Color) seasonColors(ZadSeason s) => switch (s) {
  ZadSeason.christmas => (const Color(0xFFC0392B), const Color(0xFF1E8449)),
  ZadSeason.newYear => (const Color(0xFFD4AF37), const Color(0xFF5B6EE1)),
};

/// Draws [child] with the wash on top, not catching touches.
class SeasonWash extends ConsumerWidget {
  /// Creates it.
  const new({required this.child, super.key});

  /// The app.
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final season = ref.watch(activeSeasonProvider);
    if (season == null) return child;
    final (a, b) = seasonColors(season);
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        child,
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              key: ValueKey<String>('season-wash-${season.name}'),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: AlignmentDirectional.topStart,
                  end: AlignmentDirectional.bottomEnd,
                  colors: <Color>[
                    a.withValues(alpha: 0.07),
                    b.withValues(alpha: 0.04),
                    b.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
