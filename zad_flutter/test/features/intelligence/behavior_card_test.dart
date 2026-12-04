// The weekday bars carry real short names. They used to be the first two
// letters of the full name, which in Arabic is «ال» seven times over.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/intelligence/presentation/behavior_card.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/transactions/domain/transaction.dart';

void main() {
  setUpAll(tz_data.initializeTimeZones);

  for (final (locale, names) in <(Locale, List<String>)>[
    (const Locale('ar'), <String>['سبت', 'حد', 'اتنين', 'جمعة']),
    (const Locale('ar', 'SA'), <String>['سبت', 'أحد', 'اثنين', 'جمعة']),
    (const Locale('en'), <String>['Sat', 'Sun', 'Mon', 'Fri']),
  ]) {
    testWidgets('names each weekday bar in $locale', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            nowProvider.overrideWithValue(() => DateTime.utc(2026, 9, 20, 12)),
            accountTimeZoneProvider.overrideWithValue('Africa/Cairo'),
          ],
          child: MaterialApp(
            locale: locale,
            supportedLocales: ZadL10n.supportedLocales,
            localizationsDelegates: ZadL10n.localizationsDelegates,
            home: Scaffold(
              body: BehaviorCard(
                currency: 'EGP',
                rows: <ZadTransaction>[
                  ZadTransaction.expense(
                    id: 't',
                    wallet: Wallet.cash,
                    userId: 'u',
                    title: 'غدا',
                    amount: 120,
                    category: 'أخرى',
                    createdAt: DateTime.utc(2026, 9, 19, 12),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final name in names) {
        expect(find.text(name), findsOneWidget);
      }
      expect(find.text('ال'), findsNothing);
    });
  }
}
