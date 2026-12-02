/// The chef's way in three stages: the pantry, the ideas, the cooking.
///
/// It is orientation, not data: which stage lit up is read from what the page
/// already knows (is there stock, has the chef answered). The stage the
/// customer is on breathes; the ones behind are filled. Under reduced motion
/// it holds still.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/worlds/world_card.dart';

/// The three stages as a trail of nodes. [stage] is 0 (stock the pantry),
/// 1 (ask the chef) or 2 (cook from an idea).
class ChefJourneyStrip extends StatefulWidget {
  /// Creates the strip on [stage].
  const new({required this.stage, this.readyNow = 0, super.key})
    : assert(stage >= 0 && stage <= 2, 'three stages');

  /// The stage the customer is on.
  final int stage;

  /// Dishes the pantry already covers (the server's `fromPantry`): a line
  /// under the trail when above zero.
  final int readyNow;

  @override
  State<ChefJourneyStrip> createState() => _ChefJourneyStripState();
}

class _ChefJourneyStripState extends State<ChefJourneyStrip>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _pulse
        ..stop()
        ..value = 0;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final names = <String>[
      l.chefJourneyStock,
      l.chefJourneyAsk,
      l.chefJourneyCook,
    ];
    const icons = <IconData>[
      ZadIcons.inventory,
      ZadIcons.chef,
      ZadIcons.selected,
    ];
    return ZadWorldCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              for (var i = 0; i < 3; i++) ...<Widget>[
                if (i > 0) _Link(done: i <= widget.stage),
                Expanded(
                  flex: 0,
                  child: Semantics(
                    label: l.chefJourneyStepLabel(i + 1, names[i]),
                    selected: i == widget.stage,
                    excludeSemantics: true,
                    child: _Node(
                      icon: icons[i],
                      name: names[i],
                      done: i < widget.stage,
                      current: i == widget.stage,
                      pulse: _pulse,
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (widget.readyNow > 0) ...<Widget>[
            const SizedBox(height: ZadSpacing.md),
            Text(
              l.chefCookNowCount(widget.readyNow),
              textAlign: TextAlign.center,
              style: ZadType.labelLarge.copyWith(
                color: ZadWorldColors.chef,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Link extends StatelessWidget {
  const new({required this.done});

  final bool done;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Padding(
      padding: const EdgeInsets.only(bottom: ZadSpacing.lg),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: done
              ? ZadWorldColors.chef
              : ZadWorldColors.chef.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(2),
        ),
        child: const SizedBox(height: 4),
      ),
    ),
  );
}

class _Node extends StatelessWidget {
  const new({
    required this.icon,
    required this.name,
    required this.done,
    required this.current,
    required this.pulse,
  });

  final IconData icon;
  final String name;
  final bool done;
  final bool current;
  final Animation<double> pulse;

  @override
  Widget build(BuildContext context) {
    final lit = done || current;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        AnimatedBuilder(
          animation: pulse,
          builder: (context, child) => DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: lit
                  ? ZadWorldColors.chef
                  : ZadWorldColors.chef.withValues(alpha: 0.12),
              boxShadow: current
                  ? <BoxShadow>[
                      BoxShadow(
                        color: ZadWorldColors.chef.withValues(
                          alpha: 0.18 + 0.22 * pulse.value,
                        ),
                        blurRadius: 4 + 10 * pulse.value,
                        spreadRadius: 1 + 3 * pulse.value,
                      ),
                    ]
                  : null,
            ),
            child: child,
          ),
          child: SizedBox(
            width: 48,
            height: 48,
            child: Icon(
              done ? ZadIcons.selected : icon,
              size: 24,
              color: lit ? Colors.white : ZadWorldColors.chef,
            ),
          ),
        ),
        const SizedBox(height: ZadSpacing.xs),
        Text(
          name,
          maxLines: 1,
          style: ZadType.labelMedium.copyWith(
            color: lit ? ZadColors.ink : ZadColors.slate,
            fontWeight: current ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
