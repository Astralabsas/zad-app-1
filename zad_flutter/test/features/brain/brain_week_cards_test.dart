// The two cards added to the brain page (E27d): what Zad learned this week and
// the decisions it can take back. The server says what is undoable; the card
// asks first, then calls the shared undo, and says the answer.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/brain/application/agent_actions_controller.dart';
import 'package:zad/features/brain/data/agent_actions_repository.dart';
import 'package:zad/features/brain/data/brain_week_remote.dart';
import 'package:zad/features/brain/domain/agent_action.dart';
import 'package:zad/features/brain/domain/brain_week.dart';
import 'package:zad/features/brain/presentation/brain_week_cards.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';

class _Remote implements BrainWeekRemote {
  new(this.week, {this.fail = false, this.hang = false});

  final BrainWeek week;
  final bool fail;
  final bool hang;

  @override
  Future<BrainWeek> fetch({int days = 7}) async {
    if (hang) return Completer<BrainWeek>().future;
    if (fail) throw StateError('offline');
    return week;
  }
}

class _Repo implements AgentActionsRepository {
  new(this.outcome);

  final UndoOutcome outcome;
  final List<String> undone = <String>[];

  @override
  Future<UndoOutcome> undo(AgentAction action) async {
    undone.add(action.id);
    return outcome;
  }

  @override
  List<AgentAction> cached() => const <AgentAction>[];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Actions extends AgentActionsController {
  final List<String?> touched = <String?>[];

  @override
  AgentActionsView build() => const AgentActionsView(items: <AgentAction>[]);

  @override
  Future<void> refresh() async {}

  @override
  void afterUndoElsewhere(String? table) => touched.add(table);
}

BrainWeekItem _item(
  String id,
  String tool, {
  bool undoable = true,
  String status = 'applied',
  String? summary,
  String? table = 'zad_memory',
}) => BrainWeekItem(
  id: id,
  toolName: tool,
  source: 'app_chat',
  status: status,
  createdAt: DateTime.utc(2026, 12, 1, 11),
  undoable: undoable,
  summary: summary,
  targetTable: table,
);

void main() {
  late _Repo repo;
  late _Actions actions;

  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
  });

  Future<void> pump(
    WidgetTester tester,
    BrainWeekKind kind,
    BrainWeek week, {
    bool fail = false,
    UndoOutcome outcome = const Undone('zad_memory'),
  }) async {
    repo = _Repo(outcome);
    actions = _Actions();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          brainWeekRemoteProvider.overrideWithValue(_Remote(week, fail: fail)),
          agentActionsRepositoryProvider.overrideWithValue(repo),
          agentActionsControllerProvider.overrideWith(() => actions),
          nowProvider.overrideWithValue(() => DateTime.utc(2026, 12, 2, 12)),
          accountTimeZoneProvider.overrideWithValue('Africa/Cairo'),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(child: BrainWeekCard(kind: kind)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('an empty week says so, for each list', (tester) async {
    await pump(tester, BrainWeekKind.learned, BrainWeek.empty);
    expect(find.text('اتعلّمت الأسبوع ده'), findsOneWidget);
    expect(find.text('لسه ماتعلّمتش حاجة جديدة'), findsOneWidget);

    await pump(tester, BrainWeekKind.decisions, BrainWeek.empty);
    expect(find.text('مفيش قرارات الأسبوع ده'), findsOneWidget);
  });

  testWidgets('a failed read says so and offers a retry', (tester) async {
    await pump(tester, BrainWeekKind.learned, BrainWeek.empty, fail: true);
    expect(find.text('مقدرتش أجيب أسبوع زاد'), findsOneWidget);
    expect(find.text('جرّب تاني'), findsOneWidget);
  });

  testWidgets('a read with no answer, or a refused one, ends in the retry '
      'state and not a spinner', (tester) async {
    for (final (hang, wait) in <(bool, Duration)>[
      (true, kScreenReadTimeout + const Duration(seconds: 1)),
      (false, const Duration(milliseconds: 10)),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            brainWeekRemoteProvider.overrideWithValue(
              _Remote(BrainWeek.empty, fail: !hang, hang: hang),
            ),
          ],
          child: MaterialApp(
            locale: const Locale('ar'),
            localizationsDelegates: ZadL10n.localizationsDelegates,
            supportedLocales: ZadL10n.supportedLocales,
            home: const Scaffold(
              body: BrainWeekCard(kind: BrainWeekKind.learned),
            ),
          ),
        ),
      );
      await tester.pump(wait);
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('جرّب تاني'), findsOneWidget);
    }
  });

  testWidgets('learned items: undo only where the server allows it', (
    tester,
  ) async {
    await pump(
      tester,
      BrainWeekKind.learned,
      BrainWeek(
        learned: <BrainWeekItem>[
          _item('1', 'remember', summary: 'حفظت إنك بتحب الشاي'),
          _item('2', 'update_customer_profile', undoable: false),
          _item('3', 'remember', status: 'undone', undoable: false),
        ],
        decisions: const <BrainWeekItem>[],
      ),
    );
    expect(find.text('حفظت إنك بتحب الشاي'), findsOneWidget);
    expect(find.text('ارجع فيها'), findsOneWidget);
    expect(find.text('ماتتراجعش'), findsOneWidget);
    expect(find.text('اترجع فيها'), findsOneWidget);
    // The button is a real touch target.
    expect(
      tester.getSize(find.widgetWithText(OutlinedButton, 'ارجع فيها')).height,
      greaterThanOrEqualTo(44),
    );
  });

  testWidgets('undo asks first, then calls the server and says so', (
    tester,
  ) async {
    await pump(
      tester,
      BrainWeekKind.decisions,
      BrainWeek(
        learned: const <BrainWeekItem>[],
        decisions: <BrainWeekItem>[
          _item('9', 'log_transaction', table: 'zad_transactions'),
        ],
      ),
    );
    await tester.tap(find.text('ارجع فيها'));
    await tester.pumpAndSettle();
    expect(find.text('ترجع في «تسجيل معاملة»؟'), findsOneWidget);
    // Backing out does nothing.
    await tester.tap(find.text('استنى'));
    await tester.pumpAndSettle();
    expect(repo.undone, isEmpty);

    await tester.tap(find.text('ارجع فيها'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('ارجع فيها'),
      ),
    );
    await tester.pumpAndSettle();
    expect(repo.undone, <String>['9']);
    expect(actions.touched, <String?>['zad_memory']);
    expect(find.text('رجعت في «تسجيل معاملة»'), findsOneWidget);
  });

  testWidgets('a refused undo says why and refreshes nothing', (tester) async {
    await pump(
      tester,
      BrainWeekKind.decisions,
      BrainWeek(
        learned: const <BrainWeekItem>[],
        decisions: <BrainWeekItem>[_item('9', 'log_transaction')],
      ),
      outcome: const UndoRefused(UndoFailure.newerActionExists),
    );
    await tester.tap(find.text('ارجع فيها'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('ارجع فيها'),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text(
        UndoFailure.newerActionExists.text(
          ZadL10n.of(tester.element(find.byType(BrainWeekCard))),
        ),
      ),
      findsOneWidget,
    );
    expect(actions.touched, isEmpty);
  });

  testWidgets('more than five rows fold behind show all', (tester) async {
    await pump(
      tester,
      BrainWeekKind.learned,
      BrainWeek(
        learned: <BrainWeekItem>[
          for (var i = 0; i < 7; i++)
            _item('$i', 'remember', summary: 'ملخص $i'),
        ],
        decisions: const <BrainWeekItem>[],
      ),
    );
    expect(find.text('ملخص 4'), findsOneWidget);
    expect(find.text('ملخص 5'), findsNothing);
    await tester.tap(find.text('اعرض الكل (7)'));
    await tester.pumpAndSettle();
    expect(find.text('ملخص 6'), findsOneWidget);
  });
}
