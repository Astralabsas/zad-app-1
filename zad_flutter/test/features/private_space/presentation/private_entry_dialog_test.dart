import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/private_space/domain/private_entry.dart';
import 'package:zad/features/private_space/presentation/private_entry_dialog.dart';

final DateTime _today = DateTime.utc(2026, 12, 5);

void main() {
  // Opens the dialog the way the space does; [result] holds what it returned.
  Future<void> open(
    WidgetTester tester,
    PrivateKind kind,
    void Function(PrivateEntry?) result,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ZadTheme.light(),
        locale: const Locale('ar'),
        localizationsDelegates: ZadL10n.localizationsDelegates,
        supportedLocales: ZadL10n.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async => result(
                await showPrivateEntryDialog(
                  context,
                  kind: kind,
                  id: 'e1',
                  today: _today,
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Finder inDialog(Type type) => find.descendant(
    of: find.byType(AlertDialog),
    matching: find.byType(type),
  );

  testWidgets('cancel closes the dialog with nothing', (tester) async {
    PrivateEntry? saved = const PrivateEntry(
      id: 'sentinel',
      kind: PrivateKind.note,
    );
    await open(tester, PrivateKind.note, (e) => saved = e);
    await tester.tap(inDialog(TextButton).last);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(saved, isNull);
  });

  testWidgets('save with an empty note keeps the dialog open', (tester) async {
    PrivateEntry? saved;
    await open(tester, PrivateKind.note, (e) => saved = e);
    await tester.tap(inDialog(FilledButton));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(saved, isNull);
  });

  testWidgets('an expense saves its text and amount', (tester) async {
    PrivateEntry? saved;
    await open(tester, PrivateKind.expense, (e) => saved = e);
    await tester.enterText(find.byKey(const Key('psText')), 'قهوة');
    await tester.enterText(find.byKey(const Key('psAmount')), '25');
    await tester.tap(inDialog(FilledButton));
    await tester.pumpAndSettle();
    expect(saved?.text, 'قهوة');
    expect(saved?.amount, 25);
    expect(saved?.day, _today);
  });

  testWidgets('the day button opens the date picker, which can be cancelled', (
    tester,
  ) async {
    PrivateEntry? saved;
    await open(tester, PrivateKind.note, (e) => saved = e);
    await tester.tap(inDialog(TextButton).first);
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);
    await tester.tap(
      find
          .descendant(
            of: find.byType(DatePickerDialog),
            matching: find.byType(TextButton),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsNothing);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(saved, isNull);
  });

  testWidgets('a cycle saves the chosen symptom and the severe flag', (
    tester,
  ) async {
    PrivateEntry? saved;
    await open(tester, PrivateKind.cycle, (e) => saved = e);
    await tester.tap(find.byType(FilterChip).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    await tester.tap(inDialog(FilledButton));
    await tester.pumpAndSettle();
    expect(saved?.symptoms, [kCycleSymptoms.first]);
    expect(saved?.severe, isTrue);
  });

  testWidgets('the end button opens a date picker for the period end', (
    tester,
  ) async {
    await open(tester, PrivateKind.cycle, (_) {});
    // Cycle dialog: day, then period end, then the actions.
    await tester.tap(inDialog(TextButton).at(1));
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);
  });
}
