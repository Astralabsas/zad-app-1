// A popular store opens outside the app; Amazon goes through the tagged door.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';
import 'package:zad/features/nearby/data/popular_stores_repository.dart';
import 'package:zad/features/nearby/domain/popular_stores.dart';
import 'package:zad/features/nearby/presentation/popular_stores_section.dart';
import 'package:zad/shared/affiliate/data/affiliate_repository.dart';
import 'package:zad/shared/affiliate/domain/affiliate.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';

import '../../../support/fake_url_launcher.dart';
import '../../../support/fonts.dart';
import '../../../support/tap_app.dart';

void main() {
  setUpAll(loadZadFonts);

  testWidgets('each chip opens its own store', (tester) async {
    final launcher = fakeUrlLauncher();
    final amazon = <String>[];
    final clicks = <String>[];
    await pumpTapApp(
      tester,
      const Scaffold(body: PopularStoresSection(country: 'EG')),
      overrides: [
        popularStoresProvider('EG').overrideWith(
          (ref) async => const <PopularStore>[
            (key: 'n', name: 'نون', url: 'https://noon.com/egypt', rank: 1),
            (key: 'a', name: 'أمازون', url: 'https://www.amazon.eg', rank: 2),
          ],
        ),
        accountCountryProvider.overrideWithValue('EG'),
        amazonOpenerProvider.overrideWithValue((u) async => amazon.add('$u')),
        amazonClickLoggerProvider.overrideWithValue((s) async => clicks.add(s)),
      ],
    );
    await tester.tap(find.widgetWithText(ActionChip, 'نون'));
    await tester.pump();
    expect(launcher.launched, <(String, PreferredLaunchMode)>[
      ('https://noon.com/egypt', PreferredLaunchMode.externalApplication),
    ]);
    await tester.tap(find.widgetWithText(ActionChip, 'أمازون'));
    await tester.pump();
    expect(amazon, <String>[commissionUrl('https://www.amazon.eg', 'EG')!]);
    expect(clicks, <String>['popular_stores']);
    expect(launcher.launched, hasLength(1));
  });
}
