// The track-record page (item 42): each of the three server reads shows its
// numbers, says it is empty when it is, and a failed one does not pose as
// empty. Reached from the brain hub.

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
  new({
    this.accuracy,
    this.outcomes = const <KindOutcome>[],
    this.fail = false,
  });

  final MemoryAccuracy? accuracy;
  final List<KindOutcome> outcomes;
  final bool fail;
  List<WeekTrend> trends = const <WeekTrend>[];

  @override
  Future<MemoryAccuracy?> memoryAccuracy() async => accuracy;

  @override
  Future<List<KindOutcome>> kindOutcomes() async {
    if (fail) throw Exception('down');
    return outcomes;
  }

  @override
  Future<List<WeekTrend>> weekTrends() async => trends;
}

Future<void> _pump(WidgetTester tester, _Remote remote) async {
  tester.view.physicalSize = const Size(1200, 4000);
  addTearDown(tester.view.reset);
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
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  test('the server answers read; only https trend rows are kept', () {
    expect(
      memoryAccuracyFromJson(<String, dynamic>{
        'asked': 3,
        'answered': 2,
        'yes': 1,
        'no': 1,
        'enough': false,
        'yes_pct': 50,
      }),
      (asked: 3, answered: 2, yes: 1, enough: false, yesPct: 50),
    );
    final trends = weekTrendsFromJson(<dynamic>[
      <String, dynamic>{'kind': 'trend', 'source_url': 'https://t/1'},
      <String, dynamic>{'kind': 'offer', 'source_url': 'https://t/2'},
      <String, dynamic>{'kind': 'trend', 'source_url': 'javascript:1'},
    ]);
    expect(trends.map((t) => t.url), <String>['https://t/1']);
  });

  testWidgets('nothing yet is said plainly, section by section', (
    tester,
  ) async {
    await _pump(
      tester,
      _Remote(
        accuracy: (asked: 0, answered: 0, yes: 0, enough: false, yesPct: null),
      ),
    );

    expect(find.textContaining('لسه ماسألكش'), findsOneWidget);
    expect(find.textContaining('مفيش تنبيهات'), findsOneWidget);
    expect(find.textContaining('مفيش فيديوهات'), findsOneWidget);
  });

  testWidgets('too few answers show no percentage', (tester) async {
    await _pump(
      tester,
      _Remote(
        accuracy: (asked: 3, answered: 2, yes: 2, enough: false, yesPct: 100),
      ),
    );

    expect(find.textContaining('لسه قليل'), findsOneWidget);
    expect(find.textContaining('100٪'), findsNothing);
  });

  testWidgets('numbers show, and a failed read is not an empty one', (
    tester,
  ) async {
    await _pump(
      tester,
      _Remote(
          accuracy: (asked: 8, answered: 6, yes: 5, enough: true, yesPct: 83),
          fail: true,
        )
        ..trends = const <WeekTrend>[
          (url: 'https://t/1', platform: 'tiktok', title: 'كنافة', summary: ''),
        ],
    );

    expect(find.textContaining('83'), findsOneWidget);
    expect(find.text('كنافة'), findsOneWidget);
    expect(find.textContaining('مقدرتش أجيبها'), findsOneWidget);
    expect(find.textContaining('مفيش تنبيهات'), findsNothing);
  });

  testWidgets('a message kind is named, never shown as its code', (
    tester,
  ) async {
    await _pump(
      tester,
      _Remote(
        outcomes: const <KindOutcome>[
          (kind: 'bill_reminder', sent: 4, replied: 2, acted: 1, dismissed: 0),
          (kind: 'brand_new_kind', sent: 1, replied: 0, acted: 0, dismissed: 0),
        ],
      ),
    );

    expect(find.text('تذكير فاتورة'), findsOneWidget);
    expect(find.text('رسايل تانية'), findsOneWidget);
    expect(find.textContaining('brand_new_kind'), findsNothing);
  });
}
