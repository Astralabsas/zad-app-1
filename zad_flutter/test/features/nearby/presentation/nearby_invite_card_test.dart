import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/nearby/presentation/nearby_invite_card.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';

void main() {
  testWidgets('tapping the invite card calls onTap once', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: ZadL10n.localizationsDelegates,
        supportedLocales: ZadL10n.supportedLocales,
        home: Scaffold(
          body: NearbyInviteCard(
            art: ZadIconArt.pantry,
            line: 'ادعي جيرانك',
            onTap: () => taps++,
          ),
        ),
      ),
    );
    await tester.tap(find.text('ادعي جيرانك'));
    await tester.pump();
    expect(taps, 1);
  });
}
