import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/glucose/presentation/glucose_care_screen.dart';
import 'package:zad/shared/glucose/data/glucose_repository.dart';

/// Answers the care screen's reads and records its writes.
class _Repo extends GlucoseRepository {
  // The base's parameter is private (`_ref`): no super parameter here.
  // ignore: use_super_parameters
  new(Ref ref) : super(ref);

  final List<String> acked = <String>[];
  final List<(String, Map<String, dynamic>)> commits =
      <(String, Map<String, dynamic>)>[];
  final List<String> loaded = <String>[];

  @override
  Future<Map<String, dynamic>> people() async => <String, dynamic>{
    'shared_with_me': <Map<String, dynamic>>[
      <String, dynamic>{'user_id': 'p1', 'name': 'أحمد', 'child': false},
    ],
    'children': <Map<String, dynamic>>[
      <String, dynamic>{'user_id': 'c1', 'name': 'ليلى', 'enabled': false},
    ],
  };

  @override
  Future<List<Map<String, dynamic>>> openAlerts() async =>
      <Map<String, dynamic>>[
        <String, dynamic>{'alert_id': 'al1', 'name': 'أحمد', 'phone': null},
      ];

  @override
  Future<void> ackAlert(String alertId) async => acked.add(alertId);

  @override
  Future<void> commit(String kind, Map<String, dynamic> payload) async {
    commits.add((kind, payload));
  }

  @override
  Future<Map<String, dynamic>> loadOther(String owner) async {
    loaded.add(owner);
    return <String, dynamic>{'allowed': false};
  }
}

void main() {
  late _Repo repo;

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          glucoseRepositoryProvider.overrideWith((ref) => repo = _Repo(ref)),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: const GlucoseCareScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  testWidgets('checked on them acknowledges that alert', (tester) async {
    await pump(tester);
    await tester.tap(find.byType(OutlinedButton));
    await tester.pump();
    await tester.pump();
    expect(repo.acked, ['al1']);
  });

  testWidgets('the child switch writes the glucose flag for that child', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.byType(Switch));
    await tester.pump();
    await tester.pump();
    expect(repo.commits.single.$1, 'health.glucose_enabled');
    expect(repo.commits.single.$2, <String, dynamic>{
      'for_user': 'c1',
      'on': true,
    });
  });

  testWidgets('a person who shared with me opens their page', (tester) async {
    await pump(tester);
    await tester.tap(find.widgetWithText(ListTile, 'أحمد'));
    await tester.pump();
    await tester.pump();
    expect(repo.loaded, ['p1']);
    expect(find.widgetWithText(AppBar, 'أحمد'), findsOneWidget);
  });
}
