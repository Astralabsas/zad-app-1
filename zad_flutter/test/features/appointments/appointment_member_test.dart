// An appointment for a family member: the id reaches the door, survives the
// cache and the queue, and the picker shows only to an adult with a family.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/data/sync/outbox.dart';
import 'package:zad/core/data/sync/outbox_entry.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/features/appointments/data/appointments_repository.dart';
import 'package:zad/features/appointments/data/booking_guard.dart';
import 'package:zad/features/appointments/domain/appointments.dart';
import 'package:zad/features/appointments/presentation/appointments_screen.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/domain/family_roster.dart';
import 'package:zad/shared/worlds/world_scaffold.dart';

import '../../support/quiet_household.dart';

const String _label = 'فرد من العيلة (اختياري)';

RosterMember _member(String id, String name, {bool me = false, String? kind}) =>
    RosterMember(
      id: id,
      userId: 'u-$id',
      name: name,
      isMe: me,
      kind: kind ?? 'adult',
      role: 'member',
    );

/// Sends nothing: an offline queue, as far as the dialog can tell.
class _Outbox implements Outbox {
  @override
  Future<OutboxFlushReport> flush() => Future<OutboxFlushReport>.error('off');

  @override
  List<OutboxEntry> deadLetters() => const <OutboxEntry>[];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Repo implements AppointmentsRepository {
  new(this.items);
  final List<Appointment> items;
  final List<Object?> addedFor = <Object?>[];
  final List<Object?> addedWho = <Object?>[];

  @override
  List<Appointment>? view() => items;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #add) {
      addedFor.add(invocation.namedArguments[#familyMemberId]);
      addedWho.add(invocation.namedArguments[#forPerson]);
      return Future<String>.value('new');
    }
    return super.noSuchMethod(invocation);
  }
}

class _Guard implements BookingGuard {
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<List<String>?>.value();
}

void main() {
  group('data', () {
    late Directory dir;
    late Box<String> cache;
    late Outbox outbox;
    late AppointmentsRepository repo;
    final calls = <Map<String, dynamic>>[];
    var stored = <String, dynamic>{};

    // The real remote over a fake wire, so the door's payload is what is read.
    final client = SupabaseClient(
      'https://example.supabase.co',
      'anon',
      httpClient: MockClient((request) async {
        Object body = <Object>[stored];
        if (request.url.path.endsWith('zad_commit_my_intent')) {
          final sent = jsonDecode(request.body) as Map<String, dynamic>;
          calls.add(sent);
          final payload = sent['p_payload'] as Map<String, dynamic>;
          if (sent['p_kind'] == 'appointment.added') {
            stored = <String, dynamic>{
              ...payload,
              'id': payload['item_id'],
              'user_id': 'u',
              'status': 'upcoming',
            };
          } else {
            stored = <String, dynamic>{
              ...stored,
              ...payload['patch'] as Map<String, dynamic>,
            };
          }
          body = <String, dynamic>{'ok': true};
        }
        return http.Response(
          jsonEncode(body),
          200,
          headers: <String, String>{'content-type': 'application/json'},
          request: request,
        );
      }),
    );

    setUp(() async {
      calls.clear();
      stored = <String, dynamic>{};
      dir = await Directory.systemTemp.createTemp('zad_appt_member');
      Hive.init(dir.path);
      cache = await Hive.openBox<String>('docs');
      outbox = Outbox(
        box: await Hive.openBox<String>('outbox'),
        clock: () => DateTime.utc(2026, 11, 20, 8),
        send: (e) => e.kind == OutboxKind.addAppointment
            ? repo.sendQueuedAdd(e)
            : repo.sendQueuedStatus(e),
      );
      repo = AppointmentsRepository(
        cache: cache,
        remote: SupabaseAppointmentsRemote(client),
        outbox: () => outbox,
        newId: () => 'ap-1',
        signedInUserId: () => 'u',
      );
    });

    tearDown(() async {
      await Hive.deleteFromDisk();
      await dir.delete(recursive: true);
    });

    Future<void> add(String? member) => repo.add(
      title: 'تطعيم',
      kind: 'medical',
      startsAt: DateTime.utc(2026, 12, 20, 9),
      remindMinutesBefore: 30,
      recurrence: 'once',
      familyMemberId: member,
    );

    test('the member goes to the door and a status change keeps it', () async {
      await add('m1');
      expect(repo.view()!.single.familyMemberId, 'm1', reason: 'queued');

      await outbox.flush();
      expect((calls.single['p_payload'] as Map)['family_member_id'], 'm1');
      expect(repo.view()!.single.familyMemberId, 'm1', reason: 'cached');

      await repo.setStatus('ap-1', 'done');
      expect(repo.view()!.single.familyMemberId, 'm1', reason: 'overlaid');
      await outbox.flush();
      // Absent from the patch, so the server leaves the column alone.
      expect((calls.last['p_payload'] as Map)['patch'], <String, dynamic>{
        'status': 'done',
      });
      expect(repo.view()!.single.familyMemberId, 'm1');
    });

    test('no member chosen sends no member', () async {
      await add(null);
      await outbox.flush();
      expect(
        (calls.single['p_payload'] as Map).containsKey('family_member_id'),
        isFalse,
      );
    });
  });

  group('page', () {
    setUpAll(() async {
      tz_data.initializeTimeZones();
      await initializeDateFormatting('ar');
    });

    Future<void> open(
      WidgetTester tester,
      _Repo repo,
      List<RosterMember>? members,
    ) async {
      final view =
          TestWidgetsFlutterBinding.instance.platformDispatcher.implicitView!
            ..physicalSize = const Size(800, 2800)
            ..devicePixelRatio = 1;
      addTearDown(view.reset);
      TestWidgetsFlutterBinding
          .instance
          .platformDispatcher
          .accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        disableAnimations: true,
      );
      addTearDown(
        TestWidgetsFlutterBinding
            .instance
            .platformDispatcher
            .clearAccessibilityFeaturesTestValue,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...quietHouseholdOverrides,
            kidsModeActiveProvider.overrideWithValue(false),
            accountTimeZoneProvider.overrideWithValue('Africa/Cairo'),
            appointmentsRepositoryProvider.overrideWithValue(repo),
            outboxProvider.overrideWithValue(_Outbox()),
            bookingGuardProvider.overrideWithValue(_Guard()),
            familyRosterProvider.overrideWith(
              (ref) async => members == null ? null : FamilyRoster(members),
            ),
            nowProvider.overrideWithValue(() => DateTime.utc(2026, 11, 20, 8)),
          ],
          child: MaterialApp(
            theme: ZadTheme.light(),
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: AppointmentsScreen(),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    Future<void> openDialog(WidgetTester tester) async {
      await tester.tap(find.byType(ZadHeaderAction));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
    }

    final family = <RosterMember>[
      _member('me', 'سارة', me: true),
      _member('m1', 'يوسف', kind: 'child'),
    ];

    for (final (name, members) in <(String, List<RosterMember>?)>[
      ('no family', null),
      ('nobody else', <RosterMember>[_member('me', 'سارة', me: true)]),
      (
        'a child',
        <RosterMember>[
          _member('me', 'يوسف', me: true, kind: 'child'),
          _member('m2', 'سارة'),
        ],
      ),
    ]) {
      testWidgets('the picker is hidden for $name', (tester) async {
        await open(tester, _Repo(<Appointment>[]), members);
        await openDialog(tester);
        expect(find.text(_label), findsNothing);
      });
    }

    for (final (name, taps, want) in <(String, int, String?)>[
      ('picked', 1, 'm1'),
      ('picked then unpicked', 2, null),
      ('left alone', 0, null),
    ]) {
      testWidgets('a member $name is saved as $want', (tester) async {
        final repo = _Repo(<Appointment>[]);
        await open(tester, repo, family);
        await openDialog(tester);
        expect(find.text(_label), findsOneWidget);
        expect(find.widgetWithText(FilterChip, 'سارة'), findsNothing);
        await tester.enterText(find.byType(TextField).first, 'تطعيم');
        await tester.pump();
        for (var i = 0; i < taps; i++) {
          await tester.tap(find.widgetWithText(FilterChip, 'يوسف'));
          await tester.pump();
        }
        await tester.tap(find.widgetWithText(FilledButton, 'حفظ'));
        await tester.pumpAndSettle();
        expect(repo.addedFor, <Object?>[want]);
        // The name travels too: the clash checks only read `for_person`.
        final who = want == null ? '' : 'يوسف';
        expect(repo.addedWho, <Object?>[who]);
      });
    }

    testWidgets("the card names the appointment's member", (tester) async {
      await open(
        tester,
        _Repo(<Appointment>[
          appointmentFromJson(<String, dynamic>{
            'id': 'a1',
            'title': 'تطعيم',
            'kind': 'medical',
            'starts_at': '2026-11-20T10:00:00Z',
            'family_member_id': 'm1',
          }),
        ]),
        family,
      );
      await tester.pump();
      expect(find.textContaining('لـيوسف'), findsOneWidget);
    });
  });
}
