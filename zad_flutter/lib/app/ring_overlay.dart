/// Zad's ringing screen, over everything else in the app. On a locked phone it
/// is all that shows: the app itself never appears before the phone is
/// unlocked (`MainActivity.ringOverLock`).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/shared/alerts/data/appointment_rings.dart';

/// Draws the ring over [child] while there is one.
class RingOverlay extends ConsumerStatefulWidget {
  /// Creates the overlay.
  const new({required this.child, super.key});

  /// The app.
  final Widget child;

  @override
  ConsumerState<RingOverlay> createState() => _RingOverlayState();
}

class _RingOverlayState extends ConsumerState<RingOverlay> {
  @override
  void initState() {
    super.initState();
    unawaited(ref.read(ringProvider.notifier).showLaunch());
    ref.listenManual(ringProvider, (_, ring) {
      if (ring == null) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(ref.read(ringProvider.notifier).shown());
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final ring = ref.watch(ringProvider);
    final scheme = Theme.of(context).colorScheme;
    void answer({required bool snooze}) =>
        unawaited(ref.read(ringProvider.notifier).answer(snooze: snooze));
    return Stack(
      children: <Widget>[
        widget.child,
        if (ring != null)
          Positioned.fill(
            child: BlockSemantics(
              child: Material(
                color: scheme.primary,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(ZadSpacing.gutter),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Expanded(
                          child: Center(
                            child: SingleChildScrollView(
                              child: Column(
                                children: <Widget>[
                                  Icon(
                                    Icons.alarm,
                                    size: 96,
                                    color: scheme.onPrimary,
                                  ),
                                  const SizedBox(height: ZadSpacing.lg),
                                  Text(
                                    ring.title,
                                    textAlign: TextAlign.center,
                                    style: ZadType.headlineMedium.copyWith(
                                      color: scheme.onPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: ZadSpacing.sm),
                                  Text(
                                    ring.body,
                                    textAlign: TextAlign.center,
                                    style: ZadType.titleLarge.copyWith(
                                      color: scheme.onPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: scheme.onPrimary,
                            foregroundColor: scheme.primary,
                            minimumSize: const Size.fromHeight(64),
                          ),
                          onPressed: () => answer(snooze: false),
                          child: Text(ring.done),
                        ),
                        const SizedBox(height: ZadSpacing.md),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: scheme.onPrimary,
                            side: BorderSide(color: scheme.onPrimary),
                            minimumSize: const Size.fromHeight(64),
                          ),
                          onPressed: () => answer(snooze: true),
                          child: Text(ring.snooze),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
