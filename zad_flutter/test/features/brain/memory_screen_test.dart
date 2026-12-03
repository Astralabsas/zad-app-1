// The screen's promises: what زاد knows is shown in Arabic, nothing is
// forgotten or wiped without a question, and every answer is said.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/features/brain/data/staples_remote.dart';
import 'package:zad/features/brain/presentation/memory_screen.dart';
import 'package:zad/shared/brain/application/memory_controller.dart';
import 'package:zad/shared/brain/data/memory_repository.dart';
import 'package:zad/shared/brain/domain/customer_profile.dart';
import 'package:zad/shared/brain/domain/habits.dart';
import 'package:zad/shared/brain/domain/memory_note.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';

class _Memory extends MemoryController {
  new(this.initial, {this.failure});

  final MemorySnapshot initial;
  final MemoryWriteFailure? failure;
  final List<String> calls = <String>[];

  @override
  MemoryView build() =>
      MemoryView(snapshot: initial, currency: 'EGP', hasFetched: true);

  @override
  Future<void> refresh() async {}

  @override
  Future<MemoryWriteFailure?> forget(MemoryNote note) async {
    calls.add('forget:${note.id}');
    return failure;
  }

  @override
  Future<MemoryWriteFailure?> clearOutings() async {
    calls.add('clear');
    return failure;
  }

  CustomerProfile? saved;

  @override
  Future<MemoryWriteFailure?> saveProfile(CustomerProfile profile) async {
    calls.add('save:${profile.preferredName}:${profile.gender}');
    saved = profile;
    return failure;
  }
}

class _Staples implements StaplesRemote {
  List<Staple> staples = <Staple>[];
  bool broken = false;
  bool refuse = false;
  final List<String> judged = <String>[];
  List<MutedStaple> muted = <MutedStaple>[];

  @override
  Future<List<MutedStaple>> fetchMuted() async {
    if (broken) throw Exception('offline');
    return muted;
  }

  @override
  Future<void> restore(String id) async {
    if (refuse) throw Exception('refused');
    judged.add('$id:clear');
    muted = <MutedStaple>[];
    staples = <Staple>[_milk()];
  }

  @override
  Future<List<Staple>> fetch() async {
    if (broken) throw Exception('offline');
    return staples;
  }

  @override
  Future<void> judge(String id, {required bool right}) async {
    if (refuse) throw Exception('refused');
    judged.add('$id:${right ? 'right' : 'wrong'}');
    staples = <Staple>[
      for (final s in staples)
        if (s.id != id) s else if (right) _milk(confirmed: true),
    ];
    if (!right) muted = <MutedStaple>[_mutedMilk()];
  }
}

Staple _milk({bool confirmed = false}) => Staple(
  id: 't1',
  item: 'لبن',
  cycleDays: 7,
  evidenceDays: 5,
  windowDays: 240,
  lastBought: DateTime(2026, 9, 28),
  confidencePct: 80,
  confirmed: confirmed,
);

// 22:30 UTC on 2 November is 00:30 on the 3rd in Cairo: the account's day.
MutedStaple _mutedMilk() => MutedStaple(
  id: 't1',
  item: 'لبن',
  until: DateTime.utc(2026, 11, 2, 22, 30),
);

const _note = MemoryNote(
  id: 'n1',
  scope: 'spending_pattern',
  note: 'بيصرف أكتر يوم الخميس',
  evidenceCount: 3,
);

// 2026-10-03 12:00 in Cairo.
final _now = DateTime.utc(2026, 10, 3, 9);

void main() {
  late _Memory fake;
  late _Staples staples;

  setUp(() => staples = _Staples());

  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
  });

  Future<void> pump(
    WidgetTester tester,
    MemorySnapshot snapshot, {
    MemoryWriteFailure? failure,
    String? country,
  }) async {
    fake = _Memory(snapshot, failure: failure);
    // A tall phone: the screen is one scrolling column of three cards, and
    // the default 800x600 surface cuts it off above the notes.
    tester.view
      ..physicalSize = const Size(1080, 2400)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memoryControllerProvider.overrideWith(() => fake),
          staplesRemoteProvider.overrideWithValue(staples),
          accountTimeZoneProvider.overrideWithValue('Africa/Cairo'),
          accountCountryProvider.overrideWithValue(country),
          nowProvider.overrideWithValue(() => _now),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: MemoryScreen(),
          ),
        ),
      ),
    );
  }

  testWidgets('nothing known yet says so, in every section', (tester) async {
    await pump(tester, const MemorySnapshot());

    expect(find.text('لسه مش عارفاه'), findsWidgets);
    await tester.scrollUntilVisible(find.text('لسه مفيش ذكريات'), 200);
    expect(find.text('لسه مفيش ذكريات'), findsOneWidget);
    expect(find.textContaining('لسه بيتعلم عاداتك'), findsOneWidget);
    expect(find.text('امسح خروجاتي'), findsNothing);
  });

  testWidgets('a note shows its scope in Arabic and how often it held', (
    tester,
  ) async {
    await pump(tester, const MemorySnapshot(notes: <MemoryNote>[_note]));
    await tester.scrollUntilVisible(find.text(_note.note), 200);

    expect(find.text('صرفك'), findsOneWidget);
    expect(find.text('اتأكدت 3 مرة'), findsOneWidget);
    expect(find.textContaining('spending_pattern'), findsNothing);
  });

  testWidgets('a temporary note says its last day and who it is about', (
    tester,
  ) async {
    final temporary = MemoryNote(
      id: 'n2',
      scope: 'general',
      note: 'أخو العميل أحمد قاعد عندهم في البيت',
      // Midnight after 9 October in Cairo (+03:00): the 9th is the last day.
      validUntil: DateTime.utc(2026, 10, 9, 21),
      about: const <String>['أحمد', 'البيت'],
    );
    await pump(tester, MemorySnapshot(notes: <MemoryNote>[temporary]));
    await tester.scrollUntilVisible(find.text(temporary.note), 200);

    expect(find.text('لحد 9 أكتوبر'), findsOneWidget);
    expect(find.text('عن: أحمد، البيت'), findsOneWidget);
  });

  testWidgets('a cached note past its last day is not shown', (tester) async {
    final over = MemoryNote(
      id: 'n3',
      scope: 'general',
      note: 'كان عندهم ضيوف الأسبوع اللي فات',
      validUntil: DateTime.utc(2026, 10, 2, 21),
    );
    await pump(tester, MemorySnapshot(notes: <MemoryNote>[over, _note]));
    await tester.scrollUntilVisible(find.text(_note.note), 200);

    expect(find.text(over.note), findsNothing);
    expect(find.text('لحد 2 أكتوبر'), findsNothing);
  });

  testWidgets('forgetting is asked first; "wait" keeps the note', (
    tester,
  ) async {
    await pump(tester, const MemorySnapshot(notes: <MemoryNote>[_note]));
    await tester.scrollUntilVisible(find.byTooltip('انسى دي'), 200);

    await tester.tap(find.byTooltip('انسى دي'));
    await tester.pumpAndSettle();
    expect(find.text('تنسى الملاحظة دي؟'), findsOneWidget);
    await tester.tap(find.text('استنى'));
    await tester.pumpAndSettle();
    expect(fake.calls, isEmpty);

    await tester.tap(find.byTooltip('انسى دي'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('انساها'));
    await tester.pumpAndSettle();
    expect(fake.calls, <String>['forget:n1']);
    expect(find.text('اتنسيت'), findsOneWidget);
  });

  testWidgets('a forget that did not happen says why', (tester) async {
    await pump(
      tester,
      const MemorySnapshot(notes: <MemoryNote>[_note]),
      failure: MemoryWriteFailure.offline,
    );
    await tester.scrollUntilVisible(find.byTooltip('انسى دي'), 200);

    await tester.tap(find.byTooltip('انسى دي'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('انساها'));
    await tester.pumpAndSettle();
    expect(find.text(MemoryWriteFailure.offline.message), findsOneWidget);
    expect(find.text('اتنسيت'), findsNothing);
  });

  testWidgets('outings: the figures, and a wipe that is asked first', (
    tester,
  ) async {
    await pump(
      tester,
      MemorySnapshot(
        behavior: const <String, dynamic>{'avg_weekly_spending': 700},
        visits: <PlaceVisit>[
          PlaceVisit(
            returnedAt: DateTime.utc(2026, 9, 20),
            spentTotal: 150,
            places: const <String>['كارفور'],
          ),
        ],
      ),
    );

    expect(find.text('700 EGP'), findsOneWidget);
    expect(find.text('1 خروجة'), findsOneWidget);
    expect(find.text('كارفور'), findsOneWidget);

    await tester.tap(find.text('امسح خروجاتي'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('امسحها'));
    await tester.pumpAndSettle();
    expect(fake.calls, <String>['clear']);
    expect(find.text('اتمسحت خروجاتك'), findsOneWidget);
  });

  testWidgets('the profile shows in words and saves what was chosen', (
    tester,
  ) async {
    await pump(
      tester,
      const MemorySnapshot(
        profile: CustomerProfile(
          preferredName: 'أمير',
          householdRole: 'father',
          payDay: 25,
          payFrequency: 'monthly',
        ),
      ),
    );
    expect(find.text('أمير'), findsOneWidget);
    expect(find.text('أب'), findsOneWidget);
    expect(find.text('يوم 25 · شهري'), findsOneWidget);

    await tester.tap(find.text('تعديل'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('ذكر'));
    await tester.pump();
    await tester.ensureVisible(find.text('احفظ'));
    await tester.pump();
    await tester.tap(find.text('احفظ'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(fake.calls, <String>['save:أمير:male']);
    expect(find.text('اتحفظ'), findsOneWidget);
  });

  testWidgets("Zad's voice is chosen in the form, and what the form does not "
      'show is saved as it was', (tester) async {
    await pump(
      tester,
      const MemorySnapshot(
        profile: CustomerProfile(
          preferredName: 'أمير',
          gender: 'male',
          caresFor: <String>['parents'],
        ),
      ),
    );
    expect(find.text('صوت بنت'), findsOneWidget, reason: 'never chosen');

    await tester.tap(find.text('تعديل'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.ensureVisible(find.text('صوت ولد'));
    await tester.pump();
    await tester.tap(find.text('صوت ولد'));
    await tester.pump();
    await tester.ensureVisible(find.text('احفظ'));
    await tester.pump();
    await tester.tap(find.text('احفظ'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(fake.saved?.zadVoice, 'male');
    // The form has no «مين في رعايتك» field; dropping it made the save read
    // back as a different profile and report «ماتحفظش».
    expect(fake.saved?.caresFor, <String>['parents']);
  });

  testWidgets('a Saudi account picks its region in the form (10.16); an '
      'Egyptian one never sees it', (tester) async {
    const me = MemorySnapshot(
      profile: CustomerProfile(
        preferredName: 'أمير',
        gender: 'male',
        caresFor: <String>['parents'],
      ),
    );
    await pump(tester, me, country: 'SA');
    await tester.tap(find.text('تعديل'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.ensureVisible(find.text('حجازي'));
    await tester.pump();
    expect(find.text('منطقتك'), findsOneWidget);
    await tester.tap(find.text('حجازي'));
    await tester.pump();
    await tester.ensureVisible(find.text('احفظ'));
    await tester.pump();
    await tester.tap(find.text('احفظ'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(fake.saved?.dialectRegion, 'SA_HIJAZ');

    await pump(tester, me, country: 'EG');
    await tester.tap(find.text('تعديل'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('منطقتك'), findsNothing);
    expect(find.text('حجازي'), findsNothing);
  });

  Future<void> pumpStaples(WidgetTester tester) async {
    await pump(tester, const MemorySnapshot());
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('عادات شرا لاحظها زاد'), 200);
  }

  testWidgets('a staple is shown with why, and "right" is recorded', (
    tester,
  ) async {
    staples.staples = <Staple>[_milk()];
    await pumpStaples(tester);
    expect(find.text('بتشتري لبن كل 7 يوم تقريباً'), findsOneWidget);
    expect(
      find.text(
        'ليه: 5 أيام شرا مختلفة في آخر 240 يوم، وآخر مرة 28 سبتمبر. '
        'ثقة زاد 80٪',
      ),
      findsOneWidget,
    );

    await tester.ensureVisible(find.text('صح'));
    await tester.tap(find.text('صح'));
    await tester.pumpAndSettle();
    expect(staples.judged, <String>['t1:right']);
    expect(find.text('قلت إنها صح'), findsOneWidget);
    expect(find.text('صح'), findsNothing);
    expect(find.text('غلط'), findsOneWidget, reason: 'can still change');
  });

  testWidgets('"wrong" is asked first, hides it, and can be undone at once', (
    tester,
  ) async {
    staples.staples = <Staple>[_milk()];
    await pumpStaples(tester);

    await tester.ensureVisible(find.text('غلط'));
    await tester.tap(find.text('غلط'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('استنى'));
    await tester.pumpAndSettle();
    expect(staples.judged, isEmpty);

    await tester.tap(find.text('غلط'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('أيوه، غلط'));
    await tester.pumpAndSettle();
    expect(staples.judged, <String>['t1:wrong']);
    expect(find.textContaining('بتشتري لبن'), findsNothing);
    expect(find.text('تمام، خبّيتها ٣٠ يوم'), findsOneWidget);

    await tester.tap(find.text('تراجع'));
    await tester.pumpAndSettle();
    expect(staples.judged, <String>['t1:wrong', 't1:clear']);
    expect(find.textContaining('بتشتري لبن'), findsOneWidget);
    expect(find.text('متخبّية مؤقتاً'), findsNothing);
    expect(find.text('رجّعتها'), findsOneWidget);
  });

  testWidgets('a muted staple says when it returns and can be brought back', (
    tester,
  ) async {
    staples.muted = <MutedStaple>[_mutedMilk()];
    await pumpStaples(tester);
    expect(find.text('لبن: ممكن ترجع تظهر من 3 نوفمبر'), findsOneWidget);

    await tester.ensureVisible(find.text('رجّعها'));
    await tester.tap(find.text('رجّعها'));
    await tester.pumpAndSettle();
    expect(staples.judged, <String>['t1:clear']);
    expect(find.text('متخبّية مؤقتاً'), findsNothing);
    expect(find.textContaining('بتشتري لبن'), findsOneWidget);
  });

  testWidgets('a restore that did not save says so and stays listed', (
    tester,
  ) async {
    staples
      ..muted = <MutedStaple>[_mutedMilk()]
      ..refuse = true;
    await pumpStaples(tester);
    await tester.ensureVisible(find.text('رجّعها'));
    await tester.tap(find.text('رجّعها'));
    await tester.pumpAndSettle();
    expect(find.text('ماتسجلتش. جرّب تاني.'), findsOneWidget);
    expect(find.text('رجّعها'), findsOneWidget);
  });

  testWidgets('a verdict that did not save says so and keeps the line', (
    tester,
  ) async {
    staples
      ..staples = <Staple>[_milk()]
      ..refuse = true;
    await pumpStaples(tester);
    await tester.ensureVisible(find.text('صح'));
    await tester.tap(find.text('صح'));
    await tester.pumpAndSettle();
    expect(find.text('ماتسجلتش. جرّب تاني.'), findsOneWidget);
    expect(find.text('صح'), findsOneWidget);
  });

  testWidgets('no staples, or unreadable ones, are told apart', (tester) async {
    await pumpStaples(tester);
    expect(find.textContaining('لسه مفيش: محتاج'), findsOneWidget);

    staples = _Staples()..broken = true;
    await tester.pumpWidget(const SizedBox());
    await pumpStaples(tester);
    expect(find.text('ماقدرتش أقرا العادات دلوقتي.'), findsOneWidget);
  });
}
