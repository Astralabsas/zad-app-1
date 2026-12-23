// Today's house reaches under the floating bar: its card stands clear of the
// bar on the first screen, without a scroll, and never over a room.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/home/presentation/house_scene.dart';

import '../../support/quiet_household.dart';

void main() {
  const barHeight = 102.0;
  const statusAndHeader = 80.0;

  for (final need in <bool>[true, false]) {
    for (final height in <double>[740, 891]) {
      testWidgets('the card clears the bar (need: $need, ${height.toInt()})', (
        tester,
      ) async {
        await tester.binding.setSurfaceSize(Size(360, height));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          ProviderScope(
            overrides: quietHouseholdOverrides,
            child: MaterialApp(
              theme: ZadTheme.light(),
              locale: const Locale('ar'),
              supportedLocales: ZadL10n.supportedLocales,
              localizationsDelegates: ZadL10n.localizationsDelegates,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  size: Size(360, height),
                  padding: const EdgeInsets.only(top: statusAndHeader),
                  disableAnimations: true,
                ),
                child: child!,
              ),
              home: Scaffold(
                extendBody: true,
                bottomNavigationBar: const SizedBox(height: barHeight),
                body: ListView(
                  padding: EdgeInsets.zero,
                  children: <Widget>[
                    HouseScene(
                      header: const SizedBox.shrink(),
                      rooms: <HouseRoom>[
                        for (final id in <String>[
                          'kitchen',
                          'shopping',
                          'garage',
                          'garden',
                        ])
                          HouseRoom(id: id, name: id, onTap: () => null),
                      ],
                      call: need
                          ? const HouseCall(line: 'x', room: 'kitchen')
                          : null,
                      sky: HouseSky.day,
                      askLabel: 'ask',
                      goLabel: 'go',
                      onAsk: () {},
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        final card = tester.getRect(
          find.byKey(
            ValueKey<String>(need ? 'house-need' : 'house-ask-bubble'),
          ),
        );
        expect(card.bottom, lessThanOrEqualTo(height - barHeight));
        for (final id in <String>['kitchen', 'shopping', 'garage', 'garden']) {
          final room = tester.getRect(
            find.byKey(ValueKey<String>('house-room-$id')),
          );
          expect(card.overlaps(room), isFalse, reason: id);
        }
      });
    }
  }
}
