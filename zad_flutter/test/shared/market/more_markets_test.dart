import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/money/money.dart';
import 'package:zad/core/period/market_calendar.dart';
import 'package:zad/features/nearby/domain/shein_offers.dart';
import 'package:zad/shared/affiliate/domain/affiliate.dart';
import 'package:zad/shared/market/application/arabic_variant.dart';
import 'package:zad/shared/market/domain/market.dart';
import 'package:zad/shared/market/domain/market_examples.dart';
import 'package:zad/shared/prayer/domain/prayer_day.dart';

void main() {
  const six = <String, (String, int, String)>{
    'AE': ('AED', 2, 'Asia/Dubai'),
    'KW': ('KWD', 3, 'Asia/Kuwait'),
    'QA': ('QAR', 2, 'Asia/Qatar'),
    'BH': ('BHD', 3, 'Asia/Bahrain'),
    'OM': ('OMR', 3, 'Asia/Muscat'),
    'JO': ('JOD', 3, 'Asia/Amman'),
  };

  test('each of the six has its currency, decimals, zone and a capital', () {
    six.forEach((country, want) {
      final m = marketFor(country)!;
      expect(m.currency, want.$1, reason: country);
      expect(moneyDecimals(m.currency), want.$2, reason: country);
      expect(marketTimeZone(country), want.$3, reason: country);
      expect(m.capital, isNotNull, reason: country);
      expect(kMarketCapitals[country], isNotNull, reason: country);
    });
  });

  test('prayer times work in each of the six, in order, at their capital', () {
    for (final country in six.keys) {
      final t = prayerDay(
        day: DateTime(2027, 1, 8),
        at: kMarketCapitals[country]!,
        country: country,
      ).values.toList();
      for (var i = 1; i < t.length; i++) {
        expect(t[i].isAfter(t[i - 1]), isTrue, reason: '$country $i');
      }
    }
    // Manama is not Cairo: Fajr there is earlier than Cairo's in UTC.
    final manama = prayerDay(
      day: DateTime(2027, 1, 8),
      at: kMarketCapitals['BH']!,
      country: 'BH',
    );
    final cairo = prayerDay(
      day: DateTime(2027, 1, 8),
      at: kMarketCapitals['EG']!,
      country: 'EG',
    );
    expect(manama.values.first.isBefore(cairo.values.first), isTrue);
  });

  test('no Egyptian or Saudi content reaches the six', () {
    for (final country in six.keys) {
      expect(hasAmazonStore(country), isFalse, reason: country);
      final sample = bankSample(country);
      expect(sample.title, isNot('CIB'), reason: country);
      expect(sample.title, isNot('الراجحي'), reason: country);
      expect(sample.text, isNot(contains('جنيه')), reason: country);
      expect(sample.text, isNot(contains('ريال')), reason: country);
      expect(sample.text, contains(six[country]!.$1), reason: country);
    }
  });

  test('SHEIN offers stay on Saudi Arabia and the UAE only', () {
    expect(
      <String>[
        'SA',
        'AE',
        'KW',
        'QA',
        'BH',
        'OM',
        'JO',
        'EG',
      ].where(sheinMarket),
      <String>['SA', 'AE'],
    );
  });

  test('the Gulf five read the Saudi screens; Jordan and Egypt do not', () {
    for (final c in <String>['AE', 'KW', 'QA', 'BH', 'OM', 'SA']) {
      expect(arabicVariantFor(country: c), 'SA', reason: c);
    }
    expect(arabicVariantFor(country: 'JO'), isNull);
    expect(arabicVariantFor(country: 'EG'), isNull);
  });

  test('Egypt and Saudi Arabia are unchanged', () {
    expect(hasAmazonStore('EG'), isTrue);
    expect(hasAmazonStore('SA'), isTrue);
    expect(hasAmazonStore(null), isTrue);
    expect(marketFor('EG')!.prayerMethod, 'egyptian');
    expect(marketFor('SA')!.prayerMethod, 'ummAlQura');
    expect(kMarketCapitals['EG']!.lat, 30.0444);
    expect(kMarketCapitals['SA']!.lat, 24.7136);
    expect(moneyDecimals('EGP'), 2);
    expect(moneyDecimals('SAR'), 2);
    expect(marketTimeZone('EG'), 'Africa/Cairo');
    expect(marketTimeZone('SA'), 'Asia/Riyadh');
    expect(bankSample('EG').title, 'CIB');
    expect(bankSample('SA').title, 'الراجحي');
  });
}
