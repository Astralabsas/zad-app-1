import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/shared/insights/application/insights_controller.dart';
import 'package:zad/shared/insights/domain/insight.dart';
import 'package:zad/shared/insights/presentation/question_card.dart';

ZadInsight _question(String? type) =>
    ZadInsight(id: 'q1', title: 'سؤال', body: 'تفاصيل', actionType: type);

class _Insights extends InsightsController {
  new(this.clash);

  final List<String> clash;
  final List<({String text, bool confirm})> answers = [];

  @override
  InsightsView build() => const InsightsView(pending: <ZadInsight>[]);

  @override
  Future<List<String>> answer(
    ZadInsight question,
    String text, {
    bool confirmConflict = false,
  }) async {
    answers.add((text: text, confirm: confirmConflict));
    return answers.length == 1 ? clash : <String>[];
  }
}

void main() {
  Future<void> pumpCard(
    WidgetTester tester, {
    required ZadInsight insight,
    required List<String> sent,
    VoidCallback? onDismiss,
    VoidCallback? onOpenCamera,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ZadTheme.light(),
        locale: const Locale('ar'),
        localizationsDelegates: ZadL10n.localizationsDelegates,
        supportedLocales: ZadL10n.supportedLocales,
        home: Scaffold(
          body: ListView(
            children: <Widget>[
              ZadQuestionCard(
                insight: insight,
                onAnswer: sent.add,
                onDismiss: onDismiss ?? () {},
                onOpenCamera: onOpenCamera,
              ),
            ],
          ),
        ),
      ),
    );
  }

  testWidgets('yes sends the yes answer and no sends the no answer', (
    tester,
  ) async {
    final sent = <String>[];
    await pumpCard(tester, insight: _question('yes_no'), sent: sent);
    await tester.tap(find.byType(FilledButton));
    await tester.pump();
    await tester.tap(find.byType(OutlinedButton));
    await tester.pump();
    expect(sent, [kYesAnswer, 'لأ']);
  });

  testWidgets('the close button dismisses the question', (tester) async {
    final sent = <String>[];
    var dismissed = 0;
    await pumpCard(
      tester,
      insight: _question('yes_no'),
      sent: sent,
      onDismiss: () => dismissed++,
    );
    await tester.tap(find.byType(IconButton));
    await tester.pump();
    expect(dismissed, 1);
    expect(sent, isEmpty);
  });

  testWidgets('the camera button opens the camera and answers nothing', (
    tester,
  ) async {
    final sent = <String>[];
    var opened = 0;
    await pumpCard(
      tester,
      insight: _question('camera'),
      sent: sent,
      onOpenCamera: () => opened++,
    );
    await tester.tap(find.byType(FilledButton));
    await tester.pump();
    expect(opened, 1);
    expect(sent, isEmpty);
  });

  testWidgets('a number answer sends only digits, and nothing while empty', (
    tester,
  ) async {
    final sent = <String>[];
    await pumpCard(tester, insight: _question('number'), sent: sent);
    await tester.tap(find.byType(FilledButton));
    await tester.pump();
    expect(sent, isEmpty);

    await tester.enterText(find.byType(TextField), '42');
    await tester.pump();
    await tester.tap(find.byType(FilledButton));
    await tester.pump();
    expect(sent, ['42']);
  });

  testWidgets('a free text answer sends what was typed', (tester) async {
    final sent = <String>[];
    await pumpCard(tester, insight: _question(null), sent: sent);
    await tester.enterText(find.byType(TextField), 'ماشي');
    await tester.pump();
    await tester.tap(find.byType(FilledButton));
    await tester.pump();
    expect(sent, ['ماشي']);
  });

  testWidgets('a clash asks again, and «book anyway» confirms the answer', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        insightsControllerProvider.overrideWith(() => _Insights(['تعارض'])),
      ],
    );
    addTearDown(container.dispose);
    final insights =
        container.read(insightsControllerProvider.notifier) as _Insights;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () =>
                    answerInsight(context, insights, _question(null), 'ماشي'),
                child: const Text('go'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.text('تعارض'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(FilledButton),
      ),
    );
    await tester.pumpAndSettle();
    expect(insights.answers.map((a) => (a.text, a.confirm)), [
      ('ماشي', false),
      ('ماشي', true),
    ]);
  });
}
