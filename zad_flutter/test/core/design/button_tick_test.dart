import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/components/zad_auth_surfaces.dart';
import 'package:zad/core/design/components/zad_kotlin_surfaces.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/shared/companion/domain/companion_catalog.dart';
import 'package:zad/shared/orb/domain/orb_accessory.dart';
import 'package:zad/shared/orb/domain/orb_occasion.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';

void main() {
  testWidgets('every live button ticks once, a disabled one does not', (
    tester,
  ) async {
    final ticks = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') ticks.add(call.arguments);
        return null;
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: ZadTheme.light(),
        home: Scaffold(
          body: Column(
            children: <Widget>[
              FilledButton(onPressed: () {}, child: const Text('a')),
              IconButton(onPressed: () {}, icon: const Icon(Icons.add)),
              ListTile(onTap: () {}, title: const Text('b')),
              const TextButton(onPressed: null, child: Text('off')),
            ],
          ),
        ),
      ),
    );
    for (final target in <Finder>[
      find.text('a'),
      find.byIcon(Icons.add),
      find.text('b'),
      find.text('off'),
    ]) {
      await tester.tap(target);
      await tester.pumpAndSettle();
    }
    expect(ticks, List<String>.filled(3, 'HapticFeedbackType.lightImpact'));
  });

  testWidgets(
    'ZadSwitch ticks once, meets min height, and avoids double-tick',
    (tester) async {
      final ticks = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            ticks.add(call.arguments);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: ZadTheme.light(),
          home: Scaffold(
            body: Column(
              children: <Widget>[
                InkWell(
                  onTap: () {},
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: ZadSwitch(value: false, onChanged: (_) {}),
                  ),
                ),
                const ZadSwitch(value: true, onChanged: null),
              ],
            ),
          ),
        ),
      );

      final enabled = find.byType(ZadSwitch).first;
      expect(
        tester.getSize(enabled).height,
        greaterThanOrEqualTo(kZadMinTapTarget),
      );

      final g = await tester.startGesture(tester.getCenter(enabled));
      await tester.pump(const Duration(milliseconds: 150));
      await g.up();
      await tester.pumpAndSettle();
      expect(ticks, <String>['HapticFeedbackType.lightImpact']);

      ticks.clear();
      await tester.tap(find.byType(ZadSwitch).last);
      await tester.pumpAndSettle();
      expect(ticks, isEmpty);
    },
  );

  testWidgets('ZadPrimaryButton ticks once even on a held press', (
    tester,
  ) async {
    final ticks = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') ticks.add(call.arguments);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: ZadTheme.light(),
        home: Scaffold(
          body: ZadPrimaryButton(text: 'Go', onPressed: () {}),
        ),
      ),
    );

    final g = await tester.startGesture(tester.getCenter(find.text('Go')));
    await tester.pump(const Duration(milliseconds: 150));
    await g.up();
    await tester.pumpAndSettle();
    expect(ticks, <String>['HapticFeedbackType.lightImpact']);
  });

  testWidgets('CompanionOrb ticks only when tappable and never twice', (
    tester,
  ) async {
    final ticks = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') ticks.add(call.arguments);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: ZadTheme.light(),
          home: Scaffold(
            body: Column(
              children: <Widget>[
                CompanionOrb(
                  size: 64,
                  animated: false,
                  look: const CompanionLook(),
                  accessory: OrbAccessory.none,
                  occasion: OrbOccasion.none,
                  onTap: () {},
                ),
                InkWell(
                  onTap: () {},
                  child: const CompanionOrb(
                    size: 64,
                    animated: false,
                    look: CompanionLook(),
                    accessory: OrbAccessory.none,
                    occasion: OrbOccasion.none,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byType(CompanionOrb).first);
    await tester.pump();
    expect(ticks, <String>['HapticFeedbackType.lightImpact']);

    ticks.clear();
    await tester.tap(find.byType(CompanionOrb).last);
    await tester.pump();
    expect(ticks, <String>['HapticFeedbackType.lightImpact']);
  });
}
