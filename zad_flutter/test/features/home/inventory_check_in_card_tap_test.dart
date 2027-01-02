// The pantry check-in card: each of its three answers calls its own callback
// once, and none of them calls another.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/home/presentation/inventory_check_in_card.dart';

void main() {
  final l = lookupZadL10n(const Locale('ar'));

  testWidgets('each answer calls only its own callback', (tester) async {
    final calls = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: ZadTheme.light(),
        locale: const Locale('ar'),
        localizationsDelegates: ZadL10n.localizationsDelegates,
        supportedLocales: ZadL10n.supportedLocales,
        home: Scaffold(
          body: InventoryCheckInCard(
            itemName: 'زيت',
            onDecrement: () => calls.add('decrement'),
            onFinished: () => calls.add('finished'),
            onStillHave: () => calls.add('still'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('−1'));
    await tester.pump();
    expect(calls, ['decrement']);

    await tester.tap(find.text(l.checkInDone));
    await tester.pump();
    expect(calls, ['decrement', 'finished']);

    await tester.tap(find.text(l.checkInNotYet));
    await tester.pump();
    expect(calls, ['decrement', 'finished', 'still']);
  });
}
