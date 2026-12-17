// The pilot chain medicine -> one responsible person -> pharmacy, on the phone:
// the task's facts, its card (accept, decline, record the refill, undo), the
// refill queued offline in the outbox and replayed safely, and the server's
// state change reaching the client through the live channel.

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:zad/core/data/sync/outbox.dart';
import 'package:zad/core/data/sync/outbox_entry.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/family_chore_card.dart';
import 'package:zad/features/pharmacy/presentation/medicine_tasks_strip.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/application/medicine_tasks_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/data/medicine_task_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/family_life.dart';
import 'package:zad/shared/family/domain/medicine_task.dart';
import 'package:zad/shared/pharmacy/application/pharmacy_controller.dart' as pc;
import 'package:zad/shared/pharmacy/domain/medicine.dart';
import 'package:zad/shared/sync/live_sync.dart';

import '../../support/quiet_household.dart';

Map<String, dynamic> _row({
  String id = 'c1',
  String assignedTo = 'a',
  String status = 'pending',
  bool done = false,
  List<Map<String, dynamic>>? pharmacies,
}) => <String, dynamic>{
  'id': id,
  'assigned_to': assignedTo,
  'title': 'جيب فنتولين',
  'response_status': status,
  'is_completed': done,
  'source_kind': 'medicine_refill',
  'source_ref': 'item1',
  'source_meta': <String, dynamic>{
    'item_id': 'item1',
    'item_name': 'فنتولين',
    'person': 'حمزة',
    'days_left': 3,
    'suggested_qty': 30,
    'pharmacies':
        pharmacies ??
        <Map<String, dynamic>>[
          <String, dynamic>{'name': 'صيدلية النور', 'meters': 250},
        ],
  },
};

class _Remote implements MedicineTaskRemote {
  List<Map<String, dynamic>> rows = <Map<String, dynamic>>[];
  final List<(String, int?)> dones = <(String, int?)>[];
  Map<String, dynamic> doneAnswer = <String, dynamic>{'ok': true};
  final List<String> undone = <String>[];

  @override
  Future<Map<String, dynamic>> done(String choreId, {int? quantity}) async {
    dones.add((choreId, quantity));
    return doneAnswer;
  }

  @override
  Future<List<Map<String, dynamic>>> openTasks(String familyId) async => rows;

  @override
  Future<String?> doneActionId(String choreId) async => 'act-$choreId';

  @override
  Future<Map<String, dynamic>> undo(String actionId) async {
    undone.add(actionId);
    return <String, dynamic>{'ok': true};
  }
}

const FamilyMember _dad = FamilyMember(
  id: 'a',
  userId: 'ua',
  role: FamilyRole.admin,
  alias: 'بابا',
);
const FamilyMember _sara = FamilyMember(
  id: 'b',
  userId: 'ub',
  role: FamilyRole.member,
  alias: 'سارة',
);
const Family _family = Family(
  id: 'f',
  inviteCode: 'ZAD-1A2B3C4D5E',
  members: <FamilyMember>[_dad, _sara],
);

class _FamilyCtl extends FamilyController {
  new(this.userId);
  final String userId;
  @override
  FamilyView build() =>
      FamilyView(status: const InFamily(_family), userId: userId);
  @override
  Future<void> refresh() async {}
}

class _Life extends FamilyLifeController {
  new(this.chores);
  final List<Chore> chores;
  int refreshes = 0;
  @override
  FamilyLifeView build() => FamilyLifeView(isLoading: false, chores: chores);
  @override
  Future<void> refresh() async => refreshes++;
}

class _Tasks extends MedicineTasksController {
  new(this.view, this.calls);
  final MedicineTasksView view;
  final List<String> calls;
  @override
  MedicineTasksView build() => view;
  @override
  Future<void> refresh() async {}
  @override
  Future<bool> respond(
    Chore task, {
    required bool accept,
    String? reason,
  }) async {
    calls.add('respond:$accept:${reason ?? ''}');
    return true;
  }

  @override
  Future<bool> done(Chore task, {int? quantity}) async {
    calls.add('done:$quantity');
    return true;
  }

  @override
  Future<bool> undoDone(Chore task) async {
    calls.add('undo');
    return true;
  }
}

Future<List<String>> _pump(
  WidgetTester tester, {
  required Widget body,
  required List<Chore> chores,
  String userId = 'ua',
  MedicineTasksView view = const MedicineTasksView(isLoading: false),
  pc.PharmacyView pharmacy = const pc.PharmacyView(),
}) async {
  final calls = <String>[];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        familyControllerProvider.overrideWith(() => _FamilyCtl(userId)),
        familyLifeControllerProvider.overrideWith(() => _Life(chores)),
        medicineTasksControllerProvider.overrideWith(() => _Tasks(view, calls)),
        pc.pharmacyControllerProvider.overrideWith(
          () => QuietPharmacy(pharmacy),
        ),
      ],
      child: MaterialApp(
        theme: ZadTheme.light(),
        locale: const Locale('ar'),
        supportedLocales: ZadL10n.supportedLocales,
        localizationsDelegates: ZadL10n.localizationsDelegates,
        home: Scaffold(body: SingleChildScrollView(child: body)),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return calls;
}

const FamilyMessage _message = FamilyMessage(
  id: 'm',
  senderId: 'zad_ai',
  message: 'فنتولين (حمزة) هيخلص بعد 3 يوم.',
  type: FamilyMessageType.choreAssign,
  metadata: '{"chore_id":"c1"}',
);

class _Changes implements LiveChanges {
  late StreamController<String> controller;
  String? family;

  @override
  Stream<String> watch(String userId, {String? familyId}) {
    family = familyId;
    controller = StreamController<String>();
    return controller.stream;
  }
}

void main() {
  group("the task's facts", () {
    test('are read from the chore row; a plain chore has none', () {
      final chore = Chore.fromJson(_row());
      final m = chore.medicine!;
      expect(m.itemName, 'فنتولين');
      expect(m.person, 'حمزة');
      expect(m.daysLeft, 3);
      expect(m.suggestedQty, 30);
      expect(m.pharmacies.single.name, 'صيدلية النور');
      expect(m.pharmacies.single.meters, 250);
      expect(
        Chore.fromJson(const <String, dynamic>{'id': 'x', 'title': 't'})
            .medicine,
        isNull,
      );
    });

    test('a malformed pharmacy or meta is dropped, not shown', () {
      final chore = Chore.fromJson(
        _row(
          pharmacies: <Map<String, dynamic>>[
            <String, dynamic>{'name': '', 'meters': 5},
            <String, dynamic>{'name': 'س', 'meters': -1},
            <String, dynamic>{'name': 'صيدلية', 'meters': 10},
          ],
        ),
      );
      expect(chore.medicine!.pharmacies.map((p) => p.name), <String>['صيدلية']);
      expect(MedicineTask.tryParse('medicine_refill', 'nope'), isNull);
      expect(MedicineTask.tryParse(null, <String, dynamic>{}), isNull);
    });
  });

  group('the card', () {
    testWidgets(
      'the guardian sees the proposal, the pharmacy step and answers',
      (t) async {
        final calls = await _pump(
          t,
          chores: <Chore>[Chore.fromJson(_row())],
          body: const ChoreAssignCard(
            message: _message,
            me: _dad,
            members: <FamilyMember>[_dad, _sara],
          ),
        );
        expect(find.text('جيب فنتولين'), findsOneWidget);
        expect(find.text('مستني الرد'), findsOneWidget);
        expect(find.textContaining('لـحمزة'), findsOneWidget);
        expect(find.text('الخطوة اللي بعدها: الصيدلية'), findsOneWidget);
        expect(find.text('صيدلية النور، على بعد 250 متر'), findsOneWidget);
        expect(
          t.getSize(find.widgetWithText(FilledButton, 'أقبل')).height,
          greaterThanOrEqualTo(44),
        );
        await t.tap(find.text('أقبل'));
        await t.pumpAndSettle();
        expect(calls, <String>['respond:true:']);
      },
    );

    testWidgets('no location: it says so instead of guessing a pharmacy', (
      t,
    ) async {
      await _pump(
        t,
        chores: <Chore>[
          Chore.fromJson(_row(pharmacies: <Map<String, dynamic>>[])),
        ],
        body: const ChoreAssignCard(
          message: _message,
          me: _dad,
          members: <FamilyMember>[_dad, _sara],
        ),
      );
      expect(
        find.text('مفيش موقع حديث ليك، فماقترحتش صيدلية.'),
        findsOneWidget,
      );
    });

    testWidgets('declining asks for a reason and sends it', (t) async {
      final calls = await _pump(
        t,
        chores: <Chore>[Chore.fromJson(_row())],
        body: const ChoreAssignCard(
          message: _message,
          me: _dad,
          members: <FamilyMember>[_dad, _sara],
        ),
      );
      await t.tap(find.text('أرفض'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'مسافر');
      await t.tap(find.text('ارفض المهمة'));
      await t.pumpAndSettle();
      expect(calls, <String>['respond:false:مسافر']);
    });

    testWidgets('after accepting, recording the refill asks for the quantity', (
      t,
    ) async {
      final calls = await _pump(
        t,
        chores: <Chore>[Chore.fromJson(_row(status: 'accepted'))],
        body: const ChoreAssignCard(
          message: _message,
          me: _dad,
          members: <FamilyMember>[_dad, _sara],
        ),
      );
      expect(find.text('أقبل'), findsNothing);
      expect(
        t.getSize(find.widgetWithText(FilledButton, 'سجّل التوريد')).height,
        greaterThanOrEqualTo(44),
      );
      await t.tap(find.text('سجّل التوريد'));
      await t.pumpAndSettle();
      // The server's suggestion is pre-filled; a bad number is refused.
      expect(find.widgetWithText(TextField, '30'), findsOneWidget);
      await t.enterText(find.byType(TextField), '0');
      await t.tap(find.text('سجّل'));
      await t.pumpAndSettle();
      expect(find.text('اكتب رقم من ١ لـ١٠٠٠٠.'), findsOneWidget);
      expect(calls, isEmpty);
      await t.enterText(find.byType(TextField), '60');
      await t.tap(find.text('سجّل'));
      await t.pumpAndSettle();
      expect(calls, <String>['done:60']);
    });

    testWidgets('someone else sees the state but no buttons', (t) async {
      await _pump(
        t,
        userId: 'ub',
        chores: <Chore>[Chore.fromJson(_row(status: 'accepted'))],
        body: const ChoreAssignCard(
          message: _message,
          me: _sara,
          members: <FamilyMember>[_dad, _sara],
        ),
      );
      expect(find.text('اتقبلت'), findsOneWidget);
      expect(find.text('سجّل التوريد'), findsNothing);
      expect(find.text('أقبل'), findsNothing);
    });

    testWidgets('a recorded refill can be taken back', (t) async {
      final calls = await _pump(
        t,
        chores: <Chore>[Chore.fromJson(_row(status: 'accepted', done: true))],
        body: const ChoreAssignCard(
          message: _message,
          me: _dad,
          members: <FamilyMember>[_dad, _sara],
        ),
      );
      expect(find.text('خلصت'), findsOneWidget);
      expect(find.text('الخطوة اللي بعدها: الصيدلية'), findsNothing);
      await t.tap(find.text('ارجع في التوريد'));
      await t.pumpAndSettle();
      expect(calls, <String>['undo']);
    });

    testWidgets(
      'a refill waiting for the network says so and hides the button',
      (t) async {
        await _pump(
          t,
          view: const MedicineTasksView(
            isLoading: false,
            queued: <String>{'c1'},
          ),
          chores: <Chore>[Chore.fromJson(_row(status: 'accepted'))],
          body: const ChoreAssignCard(
            message: _message,
            me: _dad,
            members: <FamilyMember>[_dad, _sara],
          ),
        );
        expect(
          find.text('اتسجّل على جهازك وهيتبعت أول ما النت يرجع.'),
          findsOneWidget,
        );
        expect(find.text('سجّل التوريد'), findsNothing);
      },
    );
  });

  group('the pharmacy screen strip', () {
    testWidgets('lists only my tasks, with the same card', (t) async {
      final mine = Chore.fromJson(_row());
      final others = Chore.fromJson(_row(id: 'c2', assignedTo: 'b'));
      await _pump(
        t,
        view: MedicineTasksView(isLoading: false, tasks: <Chore>[mine, others]),
        chores: const <Chore>[],
        body: const MedicineTasksStrip(),
      );
      expect(find.text('دوا محتاج تجيبه'), findsOneWidget);
      expect(find.text('جيب فنتولين'), findsOneWidget);
    });

    testWidgets('in a family with nothing to buy it says so', (t) async {
      await _pump(t, chores: const <Chore>[], body: const MedicineTasksStrip());
      expect(find.text('مفيش دوا محتاج توريد دلوقتي.'), findsOneWidget);
    });

    testWidgets(
      'without an assigned chore, a low-supply medicine shows instead of empty',
      (t) async {
        final concor = Medicine.fromJson(<String, dynamic>{
          'id': 'm-concor',
          'user_id': 'ua',
          'name': 'كونكور',
          'daily_dose_count': 1,
          'units_per_dose': 1.0,
          'remaining_quantity': 1,
          'is_recurring': true,
        });
        await _pump(
          t,
          chores: const <Chore>[],
          body: const MedicineTasksStrip(),
          pharmacy: pc.PharmacyView(medicines: <Medicine>[concor]),
        );
        expect(find.text('مفيش دوا محتاج توريد دلوقتي.'), findsNothing);
        expect(find.text('كونكور'), findsOneWidget);
        expect(find.text('باقي يوم'), findsOneWidget);
      },
    );
  });

  group('offline: the refill record goes through the outbox', () {
    late Directory dir;
    late Box<String> box;
    late _Remote remote;
    late Outbox outbox;
    late MedicineTaskRepository repo;
    var online = false;
    var now = DateTime.utc(2026, 12, 2, 16);
    var run = 0;

    setUp(() async {
      run++;
      dir = await Directory.systemTemp.createTemp('zad_med_task_test');
      Hive.init(dir.path);
      box = await Hive.openBox<String>('medtask$run');
      remote = _Remote();
      online = false;
      now = DateTime.utc(2026, 12, 2, 16);
      outbox = Outbox(
        box: box,
        send: (entry) async {
          if (!online) throw const SocketException('offline');
          return switch (entry.kind) {
            OutboxKind.medicineTaskDone => await repo.sendQueuedDone(entry),
            _ => throw StateError('no sender for "${entry.kind}"'),
          };
        },
        clock: () => now,
      );
      repo = MedicineTaskRepository(remote: remote, outbox: () => outbox);
    });

    tearDown(() async {
      await Hive.deleteFromDisk();
      await dir.delete(recursive: true);
    });

    test(
      'with no signal it is queued once and nothing reaches the server',
      () async {
        expect(await repo.done('c1', quantity: 30), isFalse);
        expect(await repo.done('c1', quantity: 60), isFalse);
        final queued = outbox.entries().where(
          (e) => e.kind == OutboxKind.medicineTaskDone,
        );
        expect(queued, hasLength(1), reason: 'one entry per task');
        expect(queued.single.payload['quantity'], 60, reason: 'the last count');
        expect(repo.isQueued('c1'), isTrue);
        expect(remote.dones, isEmpty);
      },
    );

    test('back online it is sent once, then the queue is empty', () async {
      await repo.done('c1', quantity: 30);
      online = true;
      now = now.add(const Duration(minutes: 10));
      final report = await outbox.flush();
      expect(report.sent, 1);
      expect(remote.dones, <(String, int?)>[('c1', 30)]);
      expect(repo.isQueued('c1'), isFalse);
    });

    test('online it goes at once', () async {
      online = true;
      expect(await repo.done('c1'), isTrue);
      expect(remote.dones, <(String, int?)>[('c1', null)]);
      expect(outbox.entries(), isEmpty);
    });

    test('a replay the server calls already-done is a success', () async {
      online = true;
      remote.doneAnswer = <String, dynamic>{'ok': true, 'already': true};
      expect(await repo.done('c1', quantity: 30), isTrue);
      expect(outbox.entries(), isEmpty);
    });

    test(
      'a refusal in words is a dead letter, never retried forever',
      () async {
        online = true;
        remote.doneAnswer = <String, dynamic>{
          'ok': false,
          'reason': 'not_accepted',
        };
        expect(await repo.done('c1', quantity: 30), isFalse);
        expect(outbox.deadLetters(), hasLength(1));
        expect(
          repo.isQueued('c1'),
          isTrue,
          reason: 'it stays visible to retry',
        );
      },
    );

    test(
      "undo goes through zad_agent_undo with the done record's action",
      () async {
        expect(await repo.undoDone('c1'), isTrue);
        expect(remote.undone, <String>['act-c1']);
      },
    );
  });

  group("the server's change reaches the client through the live channel", () {
    test('family_chores is listened to by family_id', () {
      expect(kHouseholdTables, contains('family_chores'));
    });

    testWidgets('a new task row arrives, then its answer, without a pull', (
      tester,
    ) async {
      final remote = _Remote();
      final changes = _Changes();
      final container = ProviderContainer(
        overrides: [
          familyControllerProvider.overrideWith(() => _FamilyCtl('ua')),
          familyLifeControllerProvider.overrideWith(
            () => _Life(const <Chore>[]),
          ),
          medicineTaskRepositoryProvider.overrideWithValue(
            MedicineTaskRepository(
              remote: remote,
              outbox: () => throw StateError('not used'),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      final refresher = Provider<Future<void> Function(String)>(
        (ref) =>
            (table) => refreshAfterLiveChange(ref, table),
      );
      // The screen is open: it read an empty list.
      // The family screen is open (the life controller is auto-disposed).
      container
        ..listen(familyLifeControllerProvider, (_, _) {})
        ..read(medicineTasksControllerProvider);
      await tester.pump();
      await tester.pump();
      expect(container.read(medicineTasksControllerProvider).tasks, isEmpty);

      final sync = LiveSync(
        changes: changes,
        onChange: (table) => container.read(refresher)(table),
      )..start('ua', familyId: 'f');
      expect(changes.family, 'f');

      // The server opened the task (zad_medicine_task_open): a row event.
      remote.rows = <Map<String, dynamic>>[_row()];
      changes.controller.add('family_chores');
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      var tasks = container.read(medicineTasksControllerProvider).tasks;
      expect(tasks.single.response, ChoreResponse.pending);
      expect(
        container.read(familyLifeControllerProvider.notifier),
        isA<_Life>(),
      );
      expect(
        (container.read(
          familyLifeControllerProvider.notifier,
        ) as _Life).refreshes,
        greaterThanOrEqualTo(1),
        reason: 'the chat card reads the same row',
      );

      // The guardian accepted on another phone: the same path, new state.
      remote.rows = <Map<String, dynamic>>[_row(status: 'accepted')];
      changes.controller.add('family_chores');
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      tasks = container.read(medicineTasksControllerProvider).tasks;
      expect(tasks.single.response, ChoreResponse.accepted);

      // The refill was recorded: the task leaves the open list.
      remote.rows = <Map<String, dynamic>>[];
      changes.controller.add('family_chores');
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(container.read(medicineTasksControllerProvider).tasks, isEmpty);
      unawaited(sync.stop());
      await tester.pump();
    });
  });
}
