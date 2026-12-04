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
  ZadSeason.saudi => (const Color(0xFF006C35), const Color(0xFF0B3D2E)),
  ZadSeason.emirates => (const Color(0xFF00732F), const Color(0xFF7F1D1D)),
  ZadSeason.kuwait => (const Color(0xFF007A3D), const Color(0xFFCE1126)),
  ZadSeason.qatar => (const Color(0xFF8A1538), const Color(0xFF5C0E25)),
  ZadSeason.turkeyNational => (
    const Color(0xFFC8102E),
    const Color(0xFF7F1D1D),
  ),
  ZadSeason.turkeyReligious => (
    const Color(0xFF0F766E),
    const Color(0xFF854D0E),
  ),
  // The colours of the same occasions' campaigns (`app_campaigns`).
  ZadSeason.ramadan => (const Color(0xFF172554), const Color(0xFF854D0E)),
  ZadSeason.eidFitr => (const Color(0xFF0F766E), const Color(0xFF6D28D9)),
  ZadSeason.eidAdha => (const Color(0xFF065F46), const Color(0xFF92400E)),
  ZadSeason.copticChristmas => (
    const Color(0xFF0F3D3E),
    const Color(0xFF1E3A8A),
  ),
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
