// The refill task's buttons: each one is one call on the controller, a dialog
// that is cancelled calls nothing, and the answer is said out loud.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/shared/family/application/medicine_tasks_controller.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/family_life.dart';
import 'package:zad/shared/family/presentation/medicine_task_panel.dart';

import '../../../support/fonts.dart';
import '../../../support/tap_app.dart';

const FamilyMember _dad = FamilyMember(
  id: 'a',
  userId: 'ua',
  role: FamilyRole.admin,
  alias: 'بابا',
);

Chore _chore({String status = 'pending', bool done = false}) =>
    Chore.fromJson(<String, dynamic>{
      'id': 'c1',
      'assigned_to': 'a',
      'title': 'جيب فنتولين',
      'response_status': status,
      'is_completed': done,
      'source_kind': 'medicine_refill',
      'source_ref': 'item1',
      'source_meta': const <String, dynamic>{
        'item_id': 'item1',
        'item_name': 'فنتولين',
        'days_left': 3,
        'suggested_qty': 30,
      },
    });

class _Tasks extends MedicineTasksController {
  new({this.ok = true});
  final bool ok;
  final List<String> calls = <String>[];

  @override
  MedicineTasksView build() => const MedicineTasksView(isLoading: false);

  @override
  Future<bool> respond(
    Chore task, {
    required bool accept,
    String? reason,
  }) async {
    calls.add('respond:${task.id}:$accept:$reason');
    return ok;
  }

  @override
  Future<bool> done(Chore task, {int? quantity}) async {
    calls.add('done:${task.id}:$quantity');
    return ok;
  }

  @override
  Future<bool> undoDone(Chore task) async {
    calls.add('undo:${task.id}');
    return ok;
  }
}

void main() {
  setUpAll(loadZadFonts);
  final l = lookupZadL10n(const Locale('ar'));

  Future<_Tasks> pump(
    WidgetTester tester,
    Chore chore, {
    bool ok = true,
  }) async {
    final tasks = _Tasks(ok: ok);
    await pumpTapApp(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          child: MedicineTaskPanel(
            chore: chore,
            meId: 'a',
            members: const <FamilyMember>[_dad],
          ),
        ),
      ),
      overrides: [medicineTasksControllerProvider.overrideWith(() => tasks)],
    );
    return tasks;
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets('accept takes the task', (tester) async {
    final tasks = await pump(tester, _chore());
    await tap(tester, find.text(l.choreAccept));
    expect(tasks.calls, <String>['respond:c1:true:null']);
  });

  testWidgets('reject: cancel sends nothing, no words sends no reason', (
    tester,
  ) async {
    final tasks = await pump(tester, _chore());
    await tap(tester, find.text(l.choreReject));
    await tap(tester, find.text(l.commonCancel));
    expect(find.byType(AlertDialog), findsNothing);
    expect(tasks.calls, isEmpty);

    await tap(tester, find.text(l.choreReject));
    await tap(tester, find.text(l.choreRejectConfirm));
    expect(tasks.calls, <String>['respond:c1:false:null']);

    await tap(tester, find.text(l.choreReject));
    await tester.enterText(find.byType(TextField), ' مسافر ');
    await tap(tester, find.text(l.choreRejectConfirm));
    expect(tasks.calls.last, 'respond:c1:false:مسافر');
  });

  testWidgets('record: cancel, a bad number, then the count is sent', (
    tester,
  ) async {
    final tasks = await pump(tester, _chore(status: 'accepted'));
    await tap(tester, find.text(l.medTaskDoneButton));
    await tap(tester, find.text(l.commonCancel));
    expect(find.byType(AlertDialog), findsNothing);
    expect(tasks.calls, isEmpty);

    await tap(tester, find.text(l.medTaskDoneButton));
    await tester.enterText(find.byType(TextField), '10001');
    await tap(tester, find.text(l.medTaskQtyConfirm));
    expect(find.text(l.medTaskQtyInvalid), findsOneWidget);
    await tester.enterText(find.byType(TextField), '60');
    await tap(tester, find.text(l.medTaskQtyConfirm));
    expect(tasks.calls, <String>['done:c1:60']);
    expect(find.text(l.medTaskRecorded), findsOneWidget);
  });

  testWidgets('the keyboard done key records, offline says it is queued', (
    tester,
  ) async {
    final tasks = await pump(tester, _chore(status: 'accepted'), ok: false);
    await tap(tester, find.text(l.medTaskDoneButton));
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(tasks.calls, <String>['done:c1:30']);
    expect(find.text(l.medTaskQueued), findsOneWidget);
  });

  for (final ok in <bool>[true, false]) {
    testWidgets('undo says whether it worked ($ok)', (tester) async {
      final tasks = await pump(
        tester,
        _chore(status: 'accepted', done: true),
        ok: ok,
      );
      await tap(tester, find.text(l.medTaskUndo));
      expect(tasks.calls, <String>['undo:c1']);
      expect(
        find.text(ok ? l.medTaskUndone : l.medTaskUndoFailed),
        findsOneWidget,
      );
    });
  }
}
