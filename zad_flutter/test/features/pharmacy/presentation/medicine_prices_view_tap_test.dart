// «افتح المصدر»: a plain https source opens outside the app, Amazon goes
// through the tagged door, and anything else does not open.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/pharmacy/presentation/medicine_prices_view.dart';
import 'package:zad/shared/affiliate/data/affiliate_repository.dart';
import 'package:zad/shared/affiliate/domain/affiliate.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/pharmacy/data/medicine_scan_remote.dart';

import '../../../support/fake_url_launcher.dart';
import '../../../support/fonts.dart';
import '../../../support/tap_app.dart';

WebPrice _price(String url) => (
  store: 'متجر',
  price: 50,
  currency: 'EGP',
  sourceUrl: url,
  official: false,
  fetchedAt: DateTime(2026, 9, 25),
);

void main() {
  setUpAll(() async {
    await loadZadFonts();
    await initializeDateFormatting('ar');
  });
  final l = lookupZadL10n(const Locale('ar'));

  testWidgets('each source button opens only what is safe', (tester) async {
    final launcher = fakeUrlLauncher();
    final amazon = <String>[];
    final clicks = <String>[];
    const amazonUrl = 'https://www.amazon.eg/dp/B000000000';
    await pumpTapApp(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          child: MedicinePricesView(
            prices: MedicinePrices(
              web: <WebPrice>[
                _price('https://shop.example/x'),
                _price(amazonUrl),
                _price('http://plain.example/x'),
              ],
            ),
          ),
        ),
      ),
      overrides: [
        accountCountryProvider.overrideWithValue('EG'),
        amazonOpenerProvider.overrideWithValue((u) async => amazon.add('$u')),
        amazonClickLoggerProvider.overrideWithValue((s) async => clicks.add(s)),
      ],
    );
    final buttons = find.text(l.msOpenSource);
    for (var i = 0; i < 3; i++) {
      await tester.ensureVisible(buttons.at(i));
      await tester.tap(buttons.at(i));
      await tester.pump();
    }
    expect(launcher.launched, <(String, PreferredLaunchMode)>[
      ('https://shop.example/x', PreferredLaunchMode.externalApplication),
    ]);
    expect(amazon, <String>[commissionUrl(amazonUrl, 'EG')!]);
    expect(clicks, <String>['medicine']);
  });
}
