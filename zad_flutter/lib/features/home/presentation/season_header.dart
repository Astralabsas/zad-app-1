/// The occasion on every screen (ZAD_PLAN ٨ب.٤): the shared header takes a
/// wash of the occasion's colours and a few of its particles, so a winter
/// week or the Eid shows on the pantry and the chat too, not only on Home.
///
/// Quiet: low count, a faint wash, drawn behind the header's controls. A
/// quiet period (slice 29) has no campaign, so no layer; the phone's «remove
/// animations» freezes the particles. [WorldSeasonLayer] is the same occasion
/// over a world's scene.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/features/home/application/home_campaign.dart';
import 'package:zad/features/home/presentation/campaign_banner.dart';
import 'package:zad/features/home/presentation/pines_decor.dart';
import 'package:zad/shared/campaigns/domain/campaign.dart';

/// The layer, or nothing on a day without an occasion.
class SeasonHeaderLayer extends ConsumerWidget {
  /// Creates it.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(homeCampaignProvider);
    if (active == null) return const SizedBox.shrink();
    final c = active.campaign;
    final primary = Color(c.primary);
    final secondary = Color(c.secondary);
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return IgnorePointer(
      child: Stack(
        key: ValueKey<String>('season-header-${c.eventKey}'),
        fit: StackFit.expand,
        children: <Widget>[
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: <Color>[
                  primary.withValues(alpha: 0.14),
                  secondary.withValues(alpha: 0.06),
                  secondary.withValues(alpha: 0),
                ],
              ),
            ),
          ),
          if (c.particles != CampaignParticles.none)
            CampaignParticlesLayer(
              kind: c.particles,
              tint: primary,
              intensity: _quietIntensity(active),
              still: still,
              ink: _lightInk(primary),
            ),
          if (c.decor == CampaignDecor.pines)
            PinesDecor(tint: primary, still: still),
        ],
      ),
    );
  }
}

/// The same occasion over a world's scene: the particles and the pines, no
/// wash (the scene has its own colours). Nothing on a day without one.
class WorldSeasonLayer extends ConsumerWidget {
  /// Creates it.
  const new({this.dark = false, super.key});

  /// A night scene: the particles are drawn white.
  final bool dark;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ActiveCampaign? active;
    try {
      active = ref.watch(homeCampaignProvider);
    } on Object {
      // A world is drawn everywhere, signed out and in tests too; as for the
      // orb, a season it cannot read is no season.
      return const SizedBox.shrink();
    }
    if (active == null) return const SizedBox.shrink();
    final c = active.campaign;
    final primary = Color(c.primary);
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return IgnorePointer(
      child: ClipRect(
        child: Stack(
          key: ValueKey<String>('world-season-${c.eventKey}'),
          fit: StackFit.expand,
          children: <Widget>[
            if (c.particles != CampaignParticles.none)
              CampaignParticlesLayer(
                kind: c.particles,
                tint: primary,
                intensity: _quietIntensity(active),
                still: still,
                ink: dark ? null : _lightInk(primary),
              ),
            if (c.decor == CampaignDecor.pines)
              // Half the scene's height: the world stays the picture.
              FractionallySizedBox(
                alignment: Alignment.bottomCenter,
                widthFactor: 1,
                heightFactor: 0.5,
                child: PinesDecor(tint: primary, still: still),
              ),
          ],
        ),
      ),
    );
  }
}

/// Behind everyday screens a season day stays sparse, the occasion's own days
/// a little fuller.
CampaignIntensity _quietIntensity(ActiveCampaign active) =>
    active.intensity == CampaignIntensity.peak
    ? CampaignIntensity.medium
    : CampaignIntensity.low;

/// The particles' colour on a light surface.
Color _lightInk(Color primary) => Color.lerp(primary, Colors.white, 0.25)!;
