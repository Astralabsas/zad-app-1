/// The guided tour: a light that moves over the app's real buttons and says
/// what each one is for (owner, 2026-11-09: the customer gets lost).
library;

import 'package:flutter/material.dart';
import 'package:zad/app/shell/zad_tour_card.dart';
import 'package:zad/core/design/tokens/zad_motion.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/navigation/tour_keys.dart';

export 'package:zad/shared/navigation/tour_keys.dart';

/// One stop: what it is called, what it does, and what to light.
class ZadTourStep {
  /// Creates a stop; a null [target] is said in the middle of the screen.
  const new({required this.title, required this.body, this.target});

  /// The name.
  final String title;

  /// What it does.
  final String body;

  /// The control to light.
  final GlobalKey? target;
}

/// Every stop, in order. One whose control is not on screen (the camera, when
/// Home is scrolled down) is said in the middle.
List<ZadTourStep> zadTourSteps(ZadL10n l) => <ZadTourStep>[
  ZadTourStep(title: l.tourWelcomeTitle, body: l.tourWelcomeBody),
  ZadTourStep(
    title: l.tourHomeTitle,
    body: l.tourHomeBody,
    target: ZadTourKeys.home,
  ),
  ZadTourStep(
    title: l.tourSceneTitle,
    body: l.tourSceneBody,
    target: ZadTourKeys.scene,
  ),
  ZadTourStep(
    title: l.tourMoneyTitle,
    body: l.tourMoneyBody,
    target: ZadTourKeys.menu,
  ),
  ZadTourStep(
    title: l.tourMicTitle,
    body: l.tourMicBody,
    target: ZadTourKeys.mic,
  ),
  ZadTourStep(
    title: l.tourCameraTitle,
    body: l.tourCameraBody,
    target: ZadTourKeys.camera,
  ),
  ZadTourStep(
    title: l.tourHouseTitle,
    body: l.tourHouseBody,
    target: ZadTourKeys.house,
  ),
  ZadTourStep(
    title: l.tourFamilyTitle,
    body: l.tourFamilyBody,
    target: ZadTourKeys.family,
  ),
  ZadTourStep(
    title: l.tourMoreTitle,
    body: l.tourMoreBody,
    target: ZadTourKeys.more,
  ),
  ZadTourStep(
    title: l.tourBellTitle,
    body: l.tourBellBody,
    target: ZadTourKeys.bell,
  ),
];

/// Opens the tour over the shell. It can be asked for from a page above the
/// shell (حسابي), whose controls it would light by mistake: those close first.
Future<void> showZadTour(BuildContext context) {
  final navigator = Navigator.of(context, rootNavigator: true)
    ..popUntil((route) => route.isFirst);
  final steps = zadTourSteps(context.l10n);
  return navigator.push<void>(
    PageRouteBuilder<void>(
      opaque: false,
      transitionDuration: ZadDuration.enter,
      reverseTransitionDuration: ZadDuration.quick,
      pageBuilder: (_, _, _) => ZadTourOverlay(steps: steps),
      transitionsBuilder: (_, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
    ),
  );
}

/// The overlay.
class ZadTourOverlay extends StatefulWidget {
  /// Creates the overlay for [steps].
  const new({required this.steps, super.key});

  /// The stops, in order.
  final List<ZadTourStep> steps;

  @override
  State<ZadTourOverlay> createState() => _ZadTourOverlayState();
}

class _ZadTourOverlayState extends State<ZadTourOverlay> {
  int _step = 0;

  Rect? _rectOf(GlobalKey? key) {
    final box = key?.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    // The transform, not the size alone: the bar's tabs sit in a FittedBox.
    final rect = MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );
    final screen = Offset.zero & MediaQuery.sizeOf(context);
    return screen.contains(rect.center) ? rect.inflate(ZadSpacing.sm) : null;
  }

  void _next() {
    if (_step + 1 >= widget.steps.length) {
      Navigator.of(context).pop();
    } else {
      setState(() => _step++);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final size = MediaQuery.sizeOf(context);
    final still = MediaQuery.disableAnimationsOf(context);
    final step = widget.steps[_step];
    final last = _step == widget.steps.length - 1;
    final hole = _rectOf(step.target);
    final middle = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: 0,
      height: 0,
    );
    final card = TourCard(
      key: ValueKey<int>(_step),
      step: step,
      count: l.tourStepOf('${_step + 1}', '${widget.steps.length}'),
      nextLabel: last ? l.tourDone : l.tourNext,
      skipLabel: last ? null : l.tourSkip,
      onNext: _next,
      onSkip: () => Navigator.of(context).pop(),
    );
    final switched = AnimatedSwitcher(
      duration: still ? Duration.zero : ZadDuration.quick,
      child: card,
    );

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            // The app under the light is not tapped during the tour.
            child: AbsorbPointer(
              child: TweenAnimationBuilder<Rect?>(
                tween: RectTween(end: hole ?? middle),
                duration: still ? Duration.zero : ZadDuration.settle,
                curve: ZadCurves.standard,
                builder: (_, rect, _) =>
                    CustomPaint(painter: TourScrimPainter(rect ?? middle)),
              ),
            ),
          ),
          if (hole == null)
            Positioned.fill(
              child: SafeArea(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(ZadSpacing.xl),
                    child: switched,
                  ),
                ),
              ),
            )
          else if (hole.center.dy > size.height / 2)
            Positioned(
              left: ZadSpacing.xl,
              right: ZadSpacing.xl,
              bottom: size.height - hole.top + ZadSpacing.xl,
              child: switched,
            )
          else
            Positioned(
              left: ZadSpacing.xl,
              right: ZadSpacing.xl,
              top: hole.bottom + ZadSpacing.xl,
              child: switched,
            ),
        ],
      ),
    );
  }
}
