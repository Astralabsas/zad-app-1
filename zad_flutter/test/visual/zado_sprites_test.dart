// Photographs the app's own companion (CompanionOrb) on a transparent
// background, for the promo videos. A camera, not a gate.
@Tags(['screens-png'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/companion/domain/companion_catalog.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';

import '../support/shell_harness.dart';

void main() {
  final harness = ShellHarness();
  setUpAll(harness.open);

  testWidgets('zado sprites', (tester) async {
    debugDisableShadows = false;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(600, 600);
    addTearDown(tester.view.reset);
    final container = harness.container('user-1');
    addTearDown(container.dispose);
    final out = Directory('test/visual/out/zado')..createSync(recursive: true);
    final level = ValueNotifier<double>(0);
    const key = ValueKey<String>('zado');

    Future<void> shoot(String name, CompanionState state, {double? wave}) async {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Center(
              child: RepaintBoundary(
                key: key,
                child: SizedBox.square(
                  dimension: 560,
                  child: Center(
                    child: CompanionOrb(
                      key: ValueKey<String>(name),
                      state: state,
                      size: 360,
                      look: const CompanionLook(),
                      animated: false,
                      audioLevel: level,
                      waving: wave,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 700));
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(key),
      );
      await tester.runAsync(() async {
        final image = await boundary.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('${out.path}/$name.png')
            .writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }

    for (final state in <CompanionState>[
      CompanionState.happy,
      CompanionState.speaking,
      CompanionState.celebrating,
      CompanionState.alert,
      CompanionState.idle,
    ]) {
      for (var step = 0; step <= 3; step++) {
        level.value = step / 3;
        await shoot('${state.name}_$step', state);
      }
    }
    level.value = 0;
    await shoot('wave_0', CompanionState.happy, wave: 0.25);
    await shoot('wave_1', CompanionState.happy, wave: 0.75);
    debugDisableShadows = true;
  });
}
