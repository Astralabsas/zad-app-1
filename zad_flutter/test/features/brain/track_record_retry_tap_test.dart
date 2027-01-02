// The track-record page: «إعادة المحاولة» on a failed section asks the server
// again for that section only. The link rows open a URL (platform channel),
// so they are not tapped here.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/brain/data/track_record_remote.dart';
import 'package:zad/features/brain/domain/track_record.dart';
import 'package:zad/features/brain/presentation/track_record_screen.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';

import '../../support/quiet_household.dart';

class _Remote implements TrackRecordRemote {
  int outcomeCalls = 0;
  int accuracyCalls = 0;

  @override
  Future<MemoryAccuracy?> memoryAccuracy() async {
    accuracyCalls++;
    return null;
  }

  @override
  Future<List<KindOutcome>> kindOutcomes() async {
    outcomeCalls++;
    throw Exception('down');
  }

  @override
  Future<List<WeekTrend>> weekTrends() async => const <WeekTrend>[];
}

void main() {
  testWidgets('retry asks the server again for the failed section only', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 4000);
    addTearDown(tester.view.reset);
    final remote = _Remote();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adsAllowedProvider.overrideWithValue(false),
          ...quietOrbOverrides,
          trackRecordRemoteProvider.overrideWithValue(remote),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: const TrackRecordScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(remote.outcomeCalls, 1);

    final retry = find.text(
      lookupZadL10n(const Locale('ar')).stockSignalsRetry,
    );
    expect(retry, findsOneWidget);
    await tester.tap(retry);
    await tester.pump();
    await tester.pump();
    expect(remote.outcomeCalls, 2);
    expect(remote.accuracyCalls, 1);
  });
}
