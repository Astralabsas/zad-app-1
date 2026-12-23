// The screen's promises: what زاد knows is shown in Arabic, nothing is
// forgotten or wiped without a question, and every answer is said.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/brain/data/item_preferences_remote.dart';
import 'package:zad/features/brain/data/staples_remote.dart';
import 'package:zad/features/brain/presentation/memory_screen.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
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
  Future<MemoryWriteFailure?> correct(MemoryNote note, String text) async {
    calls.add('correct:${note.id}:$text');
    return failure;
  }

  @override
  Future<MemoryWriteFailure?> setFrozen(
    MemoryNote note, {
    required bool frozen,
  }) async {
    calls.add('freeze:${note.id}:$frozen');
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

class _Unread extends MemoryController {
  @override
  MemoryView build() => MemoryView(
    snapshot: const MemorySnapshot(),
    error: StateError('offline'),
  );

  @override
  Future<void> refresh() async {}
}

class _Staples implements StaplesRemote {
  List<Staple> staples = <Staple>[];
  bool broken = false;
  bool refuse = false;
  final List<String> judged = <String>[];
  List<MutedStaple> muted = <MutedStaple>[];

  List<TwinTrait> traits = <TwinTrait>[];
  List<MutedTrait> mutedTraits = <MutedTrait>[];

  @override
  Future<List<TwinTrait>> fetchTraits() async {
    if (broken) throw Exception('offline');
    return traits;
  }

  @override
  Future<List<MutedTrait>> fetchMutedTraits() async {
    if (broken) throw Exception('offline');
    return mutedTraits;
  }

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
    if (traits.any((t) => t.id == id)) {
      if (!right) traits = <TwinTrait>[];
      return;
    }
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

TwinTrait _trait(String kind, Map<String, dynamic> value) => TwinTrait(
  id: 'x-$kind',
  kind: kind,
  value: value,
  evidence: 4,
  windowDays: 90,
  lastSeen: DateTime(2026, 9, 28),
  confidencePct: 60,
);

const _note = MemoryNote(
  id: 'n1',
  scope: 'spending_pattern',
  note: 'بيصرف أكتر يوم الخميس',
  evidenceCount: 3,
);

// 2026-10-03 12:00 in Cairo.
final _now = DateTime.utc(2026, 10, 3, 9);

class _NoPreferences implements ItemPreferencesRemote {
  @override
  Future<List<ItemPreference>> load() async => const <ItemPreference>[];

  @override
  Future<void> clear(String id) async {}
}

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
          adsAllowedProvider.overrideWithValue(false),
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

  testWidgets('never read and nothing cached says it could not load, not '
      '"no memories"', (tester) async {
    tester.view
      ..physicalSize = const Size(1080, 2400)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adsAllowedProvider.overrideWithValue(false),
          itemPreferencesRemoteProvider.overrideWithValue(_NoPreferences()),
          memoryControllerProvider.overrideWith(_Unread.new),
          staplesRemoteProvider.overrideWithValue(staples),
          accountTimeZoneProvider.overrideWithValue('Africa/Cairo'),
          accountCountryProvider.overrideWithValue(null),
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
    await tester.pump(const Duration(milliseconds: 300));
    await tester.scrollUntilVisible(find.text('ماقدرتش أحمّل'), 200);
    expect(find.text('جرّب تاني'), findsOneWidget);
    expect(find.text('لسه مفيش ذكريات'), findsNothing);
  });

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

  testWidgets('a note shows since, can be corrected and pinned', (
    tester,
  ) async {
    await pump(
      tester,
      MemorySnapshot(
        notes: <MemoryNote>[
          MemoryNote(
            id: 'n1',
            scope: 'general',
            note: 'بيحب الجبنة',
            since: DateTime.utc(2026, 3, 5),
            changedAt: DateTime.utc(2026, 11, 20),
          ),
        ],
      ),
    );
    await tester.scrollUntilVisible(find.byTooltip('مش صح، صحّحها'), 200);
    expect(find.textContaining('من 5 مارس 2026'), findsOneWidget);
    expect(find.textContaining('اتصحّحت 20 نوفمبر 2026'), findsOneWidget);

    await tester.tap(find.byTooltip('مش صح، صحّحها'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'بقى مابيحبش الجبنة');
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(fake.calls, <String>['correct:n1:بقى مابيحبش الجبنة']);

    await tester.tap(find.byTooltip('ثبّتها'));
    await tester.pumpAndSettle();
    expect(fake.calls.last, 'freeze:n1:true');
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
    expect(
      find.text(
        MemoryWriteFailure.offline.message(lookupZadL10n(const Locale('ar'))),
      ),
      findsOneWidget,
    );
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

    expect(find.text('700 ج.م'), findsOneWidget);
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
      find.text('ليه: 5 أيام شرا مختلفة في آخر 240 يوم، وآخر مرة 28 سبتمبر'),
      findsOneWidget,
    );
    expect(find.textContaining('ثقة زاد'), findsNothing);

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
    await tester.pump();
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
    // Both cards: the staples and the other traits.
    expect(find.text('ماقدرتش أقرا العادات دلوقتي.'), findsNWidgets(2));
  });

  Future<void> pumpTraits(WidgetTester tester) async {
    await pump(tester, const MemorySnapshot());
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('حاجات تانية لاحظها زاد'), 200);
  }

  testWidgets('every kind of trait is said with why', (tester) async {
    staples.traits = <TwinTrait>[
      _trait('consumption', <String, dynamic>{
        'item': 'لبن',
        'per_week': 3.5,
        'unit': 'لتر',
        'from': 'use',
      }),
      _trait('consumption', <String, dynamic>{
        'item': 'رز',
        'per_week': 1,
        'unit': null,
        'from': 'repurchase',
      }),
      _trait('weekly_rhythm', <String, dynamic>{
        'weekday': 5,
        'days_total': 11,
      }),
      _trait('season_rhythm', <String, dynamic>{
        'season': 'summer',
        'extra_pct': 40,
      }),
      _trait('commitment', <String, dynamic>{'name': 'النت', 'amount': 300}),
      _trait('transport', <String, dynamic>{'mode': 'ride', 'per_month': 5}),
    ];
    // Taller than a phone: six findings, all on one page.
    tester.view
      ..physicalSize = const Size(1080, 8000)
      ..devicePixelRatio = 2;
    await pumpTraits(tester);
    for (final line in <String>[
      'لبن: بيخلص منه حوالي 3.5 لتر في الأسبوع',
      'رز: بيخلص منه حوالي 1 في الأسبوع',
      'شرا البيت بيتكرر يوم الجمعة',
      'صرف البقالة بيزيد حوالي 40% في الصيف',
      'دفعة شهرية متكررة: النت، حوالي 300 ج.م',
      'بتدفع لتاكسي أو تطبيق عربيات (حوالي 5 في الشهر)',
    ]) {
      expect(find.text(line), findsOneWidget, reason: line);
    }
    for (final why in <String>[
      '4 مرات الكمية قلّت في المخزن',
      'تقدير من 4 مرات شرا ورا بعض',
      '4 من 11 أيام شرا كانت في اليوم ده',
      '4 سنين الموسم ده كان أعلى من المعتاد',
      '4 دفعات بينها شهر تقريباً',
      '4 أيام اتسجل فيها الصرف ده',
    ]) {
      expect(find.textContaining('ليه: $why'), findsOneWidget, reason: why);
    }
    expect(find.text('صح'), findsNWidgets(6));
    expect(find.text('غلط'), findsNWidgets(6));
  });

  testWidgets('a context rhythm says what and why, and takes "wrong"', (
    tester,
  ) async {
    staples.traits = <TwinTrait>[
      _trait('context_rhythm', <String, dynamic>{
        'pair': 'weekend',
        'higher': 'weekend',
        'gap_pct': 45,
      }),
      _trait('context_rhythm', <String, dynamic>{
        'pair': 'rain',
        'higher': 'dry',
        'gap_pct': 35,
      }),
    ];
    tester.view
      ..physicalSize = const Size(1080, 6000)
      ..devicePixelRatio = 2;
    await pumpTraits(tester);
    expect(
      find.text('بتصرف في الويك إند أكتر من باقي الأسبوع بحوالي 45%'),
      findsOneWidget,
    );
    expect(
      find.text('بتصرف في الأيام الممطرة أقل من الأيام الجافة بحوالي 35%'),
      findsOneWidget,
    );
    expect(find.textContaining('ليه: 4 اتقارنت'), findsNothing);
    expect(find.textContaining('ليه: اتقارنت 4 يوم صرف'), findsNWidgets(2));
    expect(find.text('غلط'), findsNWidgets(2));
  });

  testWidgets('a trait takes "wrong" like a staple, and can be brought back', (
    tester,
  ) async {
    staples
      ..traits = <TwinTrait>[
        _trait('transport', <String, dynamic>{'mode': 'fuel', 'per_month': 3}),
      ]
      ..mutedTraits = <MutedTrait>[
        MutedTrait(
          id: 'm1',
          kind: 'commitment',
          value: const <String, dynamic>{'name': 'الجيم', 'amount': 200},
          until: DateTime.utc(2026, 11, 2, 22, 30),
        ),
      ];
    await pumpTraits(tester);
    expect(
      find.text(
        'دفعة شهرية متكررة: الجيم، حوالي 200 ج.م: ممكن ترجع تظهر من 3 نوفمبر',
      ),
      findsOneWidget,
    );

    await tester.ensureVisible(find.text('غلط'));
    await tester.pump();
    await tester.tap(find.text('غلط'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('هنخبّيها ٣٠ يوم. بعدها'),
      findsOneWidget,
      reason: 'no word about suggesting an item',
    );
    await tester.tap(find.text('أيوه، غلط'));
    await tester.pumpAndSettle();
    expect(staples.judged, <String>['x-transport:wrong']);
    expect(find.textContaining('بتدفع بنزين'), findsNothing);

    await tester.ensureVisible(find.text('رجّعها'));
    await tester.tap(find.text('رجّعها'));
    await tester.pumpAndSettle();
    expect(staples.judged.last, 'm1:clear');
  });

  testWidgets('no other traits yet says so', (tester) async {
    await pumpTraits(tester);
    expect(find.text('لسه مفيش دليل كفاية.'), findsOneWidget);
  });
}
