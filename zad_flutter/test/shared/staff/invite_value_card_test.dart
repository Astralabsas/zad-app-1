import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/app/auth_gate.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/data/sync/outbox.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/features/auth/presentation/login_screen.dart';
import 'package:zad/features/auth/presentation/sign_up_view.dart';
import 'package:zad/shared/auth/data/auth_gateway.dart';
import 'package:zad/shared/budget/data/budget_repository.dart';
import 'package:zad/shared/insights/data/insights_repository.dart';
import 'package:zad/shared/notifications/data/notifications_remote.dart';
import 'package:zad/shared/notifications/data/notifications_repository.dart';
import 'package:zad/shared/proposals/data/proposals_repository.dart';
import 'package:zad/shared/proposals/domain/transaction_proposal.dart';
import 'package:zad/shared/settings/data/settings_repository.dart';
import 'package:zad/shared/staff/invite_value_card_screen.dart';
import 'package:zad/shared/staff/staff_card.dart';
import 'package:zad/shared/staff/staff_remote.dart';
import 'package:zad/shared/subscriptions/data/subscriptions_remote.dart';
import 'package:zad/shared/subscriptions/data/subscriptions_repository.dart';
import 'package:zad/shared/transactions/data/transactions_remote.dart';
import 'package:zad/shared/transactions/data/transactions_repository.dart';

import '../../support/quiet_household.dart';

class _FakeInviteCardRemote implements InviteCardRemote {
  new({InviteCardPreview? previewData, this.previewError})
    : _previewData = previewData ?? _defaultPreview();

  static InviteCardPreview _defaultPreview() => InviteCardPreview(
    inviterAlias: 'أبو عمر',
    staffRole: 'driver',
    staffLabel: 'علي',
    trips: <InviteCardTrip>[
      InviteCardTrip(
        id: '11111111-2222-3333-4444-555555555555',
        title: 'توصيل المدرسة',
        place: 'مدرسة النور',
        at: DateTime.parse('2026-12-19T07:30:00Z'),
        status: 'pending',
        responseStatus: 'pending',
      ),
    ],
  );

  final InviteCardPreview _previewData;
  Exception? previewError;
  Exception? respondError;
  final List<String> previewCalls = <String>[];
  final List<(String code, String tripId, String action)> respondCalls =
      <(String, String, String)>[];

  @override
  Future<InviteCardPreview> preview(String code) async {
    previewCalls.add(code);
    if (previewError != null) throw previewError!;
    return _previewData;
  }

  @override
  Future<InviteCardTripResponse> respond({
    required String code,
    required String tripId,
    required String action,
  }) async {
    respondCalls.add((code, tripId, action));
    if (respondError != null) throw respondError!;
    return InviteCardTripResponse(
      tripId: tripId,
      action: action,
      status: action == 'decline' ? 'cancelled' : 'pending',
      responseStatus: action == 'decline' ? 'declined' : 'approved',
    );
  }
}

class _FakeAuthGateway implements AuthGateway {
  @override
  String? get currentUserId => null;

  @override
  Stream<String?> get userIdChanges => const Stream<String?>.empty();

  @override
  Future<void> signIn({
    required String email,
    required String password,
  }) async {}

  @override
  Future<SignUpOutcome> signUp({
    required String email,
    required String password,
    required String name,
    String? country,
    String? currency,
  }) async => SignUpOutcome.signedIn;

  @override
  Future<void> sendPasswordReset(String email) async {}

  @override
  Future<void> signOut() async {}
}

class _OfflineTxns implements TransactionsRemote {
  @override
  Future<Map<String, dynamic>?> updateReturning(
    Map<String, dynamic> patch,
  ) async => null;

  @override
  Future<void> delete(String id) async {}

  @override
  Future<bool> exists(String id) async => false;

  @override
  Future<List<Map<String, dynamic>>> fetchPeriod({
    required String userId,
    required DateTime startsAt,
    required DateTime endsAt,
  }) => Future<List<Map<String, dynamic>>>.error(
    const SocketException('offline'),
  );

  @override
  Future<Map<String, dynamic>?> upsertReturning(Map<String, dynamic> row) =>
      Future<Map<String, dynamic>?>.error(const SocketException('offline'));
}

class _OfflineBudget implements BudgetRemote {
  @override
  Future<Map<String, dynamic>> fetch({
    required String userId,
    required String timeZone,
  }) => Future<Map<String, dynamic>>.error(const SocketException('offline'));
}

class _OfflineSettings implements SettingsRemote {
  @override
  Future<Map<String, dynamic>?> fetch({required String userId}) =>
      Future<Map<String, dynamic>?>.error(const SocketException('offline'));

  @override
  Future<Map<String, dynamic>?> upsertReturning(Map<String, dynamic> row) =>
      Future<Map<String, dynamic>?>.error(const SocketException('offline'));
}

class _OfflineProposals implements ProposalsRemote {
  @override
  Future<List<Map<String, dynamic>>> fetchOpen({required String userId}) =>
      Future<List<Map<String, dynamic>>>.error(
        const SocketException('offline'),
      );

  @override
  Future<Map<String, dynamic>> resolve({
    required String proposalId,
    required ProposalDecision decision,
  }) => Future<Map<String, dynamic>>.error(const SocketException('offline'));
}

class _OfflineSubscriptions implements SubscriptionsRemote {
  @override
  Future<List<Map<String, dynamic>>> fetchAll({required String userId}) =>
      Future<List<Map<String, dynamic>>>.error(
        const SocketException('offline'),
      );

  @override
  Future<Map<String, dynamic>?> upsertReturning(Map<String, dynamic> row) =>
      Future<Map<String, dynamic>?>.error(const SocketException('offline'));

  @override
  Future<void> remove(String id) =>
      Future<void>.error(const SocketException('offline'));
}

class _OfflineInsights implements InsightsRemote {
  @override
  Future<List<Map<String, dynamic>>> fetchPending(String userId) =>
      Future<List<Map<String, dynamic>>>.error(
        const SocketException('offline'),
      );

  @override
  Future<void> setStatus(String id, String status, {String? reason}) =>
      Future<void>.error(const SocketException('offline'));

  @override
  Future<String?> statusOf(String id) =>
      Future<String?>.error(const SocketException('offline'));

  @override
  Future<DateTime?> markSeen(String id, DateTime at) =>
      Future<DateTime?>.error(const SocketException('offline'));

  @override
  Future<void> remember({
    required String userId,
    required String scope,
    required String note,
    required double confidence,
  }) => Future<void>.error(const SocketException('offline'));
}

class _OfflineNotifications implements NotificationsRemote {
  @override
  Future<List<Map<String, dynamic>>> fetchLatest({
    required String userId,
    required int limit,
  }) => Future<List<Map<String, dynamic>>>.error(
    const SocketException('offline'),
  );

  @override
  Future<Map<String, dynamic>?> markReadReturning(String id) =>
      Future<Map<String, dynamic>?>.error(const SocketException('offline'));

  @override
  Future<void> markAllRead({required String userId, required DateTime upTo}) =>
      Future<void>.error(const SocketException('offline'));

  @override
  Future<int> unreadUpTo({required String userId, required DateTime upTo}) =>
      Future<int>.error(const SocketException('offline'));
}

class _FakeStaffRemote extends StaffRemote {
  new() : super(quietSupabase);

  @override
  Future<StaffBoard> board(String familyId) async => (
    staff: <StaffMember>[
      (
        id: 'st-1',
        kind: 'driver',
        label: 'علي',
        code: 'DRV1234',
        claimed: false,
      ),
    ],
    trips: <Trip>[
      (
        id: 'tr-1',
        staffId: 'st-1',
        title: 'توصيل المدرسة',
        place: 'مدرسة النور',
        at: null,
        status: 'pending',
      ),
    ],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('ar');
    tz_data.initializeTimeZones();
  });

  group('HttpInviteCardRemote', () {
    test(
      'preview and respond send expected JSON and parse responses',
      () async {
        final requests = <Map<String, dynamic>>[];
        final client = MockClient((req) async {
          expect(
            req.url.toString(),
            'https://proj.supabase.co/functions/v1/zad-invite-card',
          );
          expect(req.headers['apikey'], 'anon-key');
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          requests.add(body);
          if (body['action'] == 'preview') {
            return http.Response(
              jsonEncode(<String, dynamic>{
                'ok': true,
                'inviter_alias': 'أبو عمر',
                'staff_role': 'driver',
                'trips': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'id': 'tr-1',
                    'title': 'توصيل المدرسة',
                    'place': 'مدرسة النور',
                    'status': 'pending',
                    'response_status': 'pending',
                  },
                ],
              }),
              200,
              headers: const <String, String>{
                'content-type': 'application/json; charset=utf-8',
              },
            );
          }
          return http.Response(
            jsonEncode(<String, dynamic>{
              'ok': true,
              'trip_id': 'tr-1',
              'action': 'approve',
              'status': 'pending',
              'response_status': 'approved',
            }),
            200,
            headers: const <String, String>{
              'content-type': 'application/json; charset=utf-8',
            },
          );
        });

        final remote = HttpInviteCardRemote(
          client: client,
          supabaseUrl: 'https://proj.supabase.co/',
          anonKey: 'anon-key',
        );
        final preview = await remote.preview('drv1234');
        expect(preview.inviterAlias, 'أبو عمر');
        expect(preview.staffRole, 'driver');
        expect(preview.trips.single.title, 'توصيل المدرسة');

        final res = await remote.respond(
          code: 'drv1234',
          tripId: 'tr-1',
          action: 'approve',
        );
        expect(res.responseStatus, 'approved');
        expect(requests, <Map<String, dynamic>>[
          <String, dynamic>{'action': 'preview', 'code': 'DRV1234'},
          <String, dynamic>{
            'action': 'approve',
            'code': 'DRV1234',
            'trip_id': 'tr-1',
          },
        ]);
      },
    );

    test('maps 429 to rate_limited and empty URL to offline', () async {
      final limitedRemote = HttpInviteCardRemote(
        client: MockClient(
          (_) async => http.Response(
            jsonEncode(<String, dynamic>{'ok': false, 'error': 'rate_limited'}),
            429,
          ),
        ),
        supabaseUrl: 'https://proj.supabase.co',
        anonKey: 'anon-key',
      );
      await expectLater(
        () => limitedRemote.preview('DRV1234'),
        throwsA(
          isA<InviteCardException>().having(
            (e) => e.reason,
            'reason',
            'rate_limited',
          ),
        ),
      );

      final offlineRemote = HttpInviteCardRemote(
        client: MockClient((_) async => http.Response('{}', 200)),
        supabaseUrl: '',
      );
      await expectLater(
        () => offlineRemote.preview('DRV1234'),
        throwsA(
          isA<InviteCardException>().having(
            (e) => e.reason,
            'reason',
            'offline',
          ),
        ),
      );
    });
  });

  group('InviteValueCardScreen', () {
    testWidgets('shows preview and approves or declines a trip before signup', (
      tester,
    ) async {
      final remote = _FakeInviteCardRemote();
      var continued = false;
      var savedCode = '';

      await tester.pumpWidget(
        ProviderScope(
          overrides: [inviteCardRemoteProvider.overrideWithValue(remote)],
          child: MaterialApp(
            theme: ZadTheme.light(),
            locale: const Locale('ar'),
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: InviteValueCardScreen(
                code: 'drv1234',
                onContinueToSignup: () => continued = true,
                onSaveCode: (c) async => savedCode = c,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(remote.previewCalls, <String>['DRV1234']);
      expect(find.text('أبو عمر'), findsOneWidget);
      expect(find.text('سواق'), findsOneWidget);
      expect(find.text('توصيل المدرسة'), findsOneWidget);
      expect(find.text('مدرسة النور'), findsOneWidget);

      // Save code action.
      await tester.tap(find.byIcon(Icons.bookmark_add_outlined));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(savedCode, 'DRV1234');

      // Approve trip.
      const approveKey = ValueKey<String>(
        'invite-trip-approve-11111111-2222-3333-4444-555555555555',
      );
      await tester.tap(find.byKey(approveKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(remote.respondCalls, <(String, String, String)>[
        ('DRV1234', '11111111-2222-3333-4444-555555555555', 'approve'),
      ]);
      expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);

      // Continue to signup.
      await tester.tap(find.text('سجّل دلوقتي'));
      await tester.pump();
      expect(continued, isTrue);
    });

    testWidgets('declining a trip marks it cancelled and retry recovers', (
      tester,
    ) async {
      final remote = _FakeInviteCardRemote(
        previewError: const InviteCardException('rate_limited'),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [inviteCardRemoteProvider.overrideWithValue(remote)],
          child: MaterialApp(
            theme: ZadTheme.light(),
            locale: const Locale('ar'),
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: InviteValueCardScreen(code: 'DRV1234'),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('جرّب تاني'), findsOneWidget);
      remote.previewError = null;
      await tester.tap(find.text('جرّب تاني'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(remote.respondCalls.single.$3, 'decline');
      expect(find.byIcon(Icons.cancel_outlined), findsOneWidget);
    });
  });

  group('ZadAuthGate staffInvite capture', () {
    late Box<String> documents;
    late Box<String> chatBox;
    late Box<String> transactions;
    late Box<String> outboxBox;
    late Box<String> subsBox;
    late Box<String> deviceBox;

    const channel = MethodChannel('zad/link');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    setUp(() async {
      Hive.init('unused');
      documents = await Hive.openBox<String>('documents', bytes: Uint8List(0));
      transactions = await Hive.openBox<String>(
        'transactions',
        bytes: Uint8List(0),
      );
      outboxBox = await Hive.openBox<String>('outbox', bytes: Uint8List(0));
      subsBox = await Hive.openBox<String>(
        'subscriptions',
        bytes: Uint8List(0),
      );
      deviceBox = await Hive.openBox<String>('device', bytes: Uint8List(0));
      chatBox = await Hive.openBox<String>('chat', bytes: Uint8List(0));
    });

    tearDown(() async {
      messenger.setMockMethodCallHandler(channel, null);
      await Hive.close();
    });

    testWidgets(
      'captures staff_invite link before splash/intro and routes to SignUpView',
      (tester) async {
        final now = DateTime.parse('2026-12-18T12:00:00Z');
        final fakeRemote = _FakeInviteCardRemote();
        messenger.setMockMethodCallHandler(
          channel,
          (call) async => <String, String?>{
            'to': 'staff_invite',
            'code': 'DRV7788',
          },
        );

        late TransactionsRepository txns;
        final outbox = Outbox(
          box: outboxBox,
          send: (entry) => txns.sendQueued(entry),
          clock: () => now,
        );
        txns = TransactionsRepository(
          cache: transactions,
          remote: _OfflineTxns(),
          outbox: () => outbox,
          newId: () => 'txn',
          signedInUserId: () => null,
        );

        final container = ProviderContainer(
          overrides: [
            ...quietHouseholdOverrides,
            authGatewayProvider.overrideWithValue(_FakeAuthGateway()),
            signedInUserIdProvider.overrideWithValue(() => null),
            nowProvider.overrideWithValue(() => now),
            inviteCardRemoteProvider.overrideWithValue(fakeRemote),
            localStoreProvider.overrideWithValue(
              ZadLocalStore(
                outbox: outboxBox,
                transactions: transactions,
                documents: documents,
                chat: chatBox,
                inventory: chatBox,
                shopping: chatBox,
                pharmacy: chatBox,
                subscriptions: subsBox,
                device: deviceBox,
              ),
            ),
            transactionsRepositoryProvider.overrideWithValue(txns),
            budgetRepositoryProvider.overrideWithValue(
              BudgetRepository(
                cache: documents,
                remote: _OfflineBudget(),
                signedInUserId: () => null,
              ),
            ),
            insightsRepositoryProvider.overrideWithValue(
              InsightsRepository(
                cache: documents,
                remote: _OfflineInsights(),
                outbox: () => outbox,
                signedInUserId: () => null,
              ),
            ),
            notificationsRepositoryProvider.overrideWithValue(
              NotificationsRepository(
                cache: documents,
                remote: _OfflineNotifications(),
                outbox: () => outbox,
                signedInUserId: () => null,
              ),
            ),
            subscriptionsRepositoryProvider.overrideWithValue(
              SubscriptionsRepository(
                cache: subsBox,
                remote: _OfflineSubscriptions(),
                outbox: () => outbox,
                newId: () => 'sub',
                signedInUserId: () => null,
              ),
            ),
            settingsRepositoryProvider.overrideWithValue(
              SettingsRepository(
                cache: documents,
                remote: _OfflineSettings(),
                outbox: () => outbox,
                signedInUserId: () => null,
                now: () => now,
              ),
            ),
            proposalsRepositoryProvider.overrideWithValue(
              ProposalsRepository(
                cache: documents,
                remote: _OfflineProposals(),
                signedInUserId: () => null,
              ),
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: ZadTheme.light(),
              locale: const Locale('ar'),
              home: const Directionality(
                textDirection: TextDirection.rtl,
                child: ZadAuthGate(),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.byType(InviteValueCardScreen), findsOneWidget);
        expect(find.text('DRV7788'), findsOneWidget);
        expect(find.text('توصيل المدرسة'), findsOneWidget);

        await tester.tap(find.text('سجّل دلوقتي'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(deviceBox.get(kPendingStaffInviteKey), 'DRV7788');
        expect(find.byType(LoginScreen), findsOneWidget);
        expect(find.byType(SignUpView), findsOneWidget);
      },
    );
  });

  group('StaffCard invite link actions', () {
    testWidgets('unclaimed staff exposes copy, share, and new trip actions', (
      tester,
    ) async {
      final clipboardCalls = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {
              final args = call.arguments as Map<Object?, Object?>;
              clipboardCalls.add(args['text'] as String? ?? '');
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );

      String? sharedText;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            staffRemoteProvider.overrideWithValue(_FakeStaffRemote()),
          ],
          child: MaterialApp(
            theme: ZadTheme.light(),
            locale: const Locale('ar'),
            home: Scaffold(
              body: Directionality(
                textDirection: TextDirection.rtl,
                child: StaffCard(
                  familyId: 'fam-1',
                  onShare: (text, {subject}) async => sharedText = text,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('مشوار جديد'), findsOneWidget);
      expect(find.text('انسخ'), findsOneWidget);
      expect(find.text('مشاركة'), findsOneWidget);

      await tester.tap(find.text('انسخ'));
      await tester.pump();
      expect(clipboardCalls, <String>[
        'zad://open?to=staff_invite&code=DRV1234',
      ]);

      await tester.tap(find.text('مشاركة'));
      await tester.pump();
      expect(sharedText, contains('zad://open?to=staff_invite&code=DRV1234'));
      expect(sharedText, contains('DRV1234'));
    });
  });
}
