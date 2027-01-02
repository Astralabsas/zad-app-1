// «تحليل زاد»: the figures are the server's, a day is picked on the plot, and
// without an answer the phone's own cards stand in.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/intelligence/domain/category_shown.dart';
import 'package:zad/features/intelligence/presentation/analysis/analysis_categories.dart';
import 'package:zad/features/intelligence/presentation/analysis/analysis_findings.dart';
import 'package:zad/features/intelligence/presentation/analysis/analysis_hours.dart';
import 'package:zad/features/intelligence/presentation/analysis/analysis_needs.dart';
import 'package:zad/features/intelligence/presentation/analysis/analysis_plot.dart';
import 'package:zad/features/intelligence/presentation/analysis/analysis_preview.dart';
import 'package:zad/features/intelligence/presentation/analysis/analysis_rows.dart';
import 'package:zad/features/intelligence/presentation/brain_pulse.dart';
import 'package:zad/features/intelligence/presentation/intelligence_screen.dart';
import 'package:zad/shared/chat/application/chat_controller.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/navigation/zad_slots.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/zad_world.dart';

import '../../support/shell_harness.dart';

Map<String, dynamic> _fixture(String name) => jsonDecode(
  File('test/features/intelligence/fixtures/analysis_$name.json')
      .readAsStringSync(),
) as Map<String, dynamic>;

class _Chat extends ChatController {
  final List<String> sent = <String>[];

  @override
  ChatView build() => const ChatView();

  @override
  Future<void> send(String raw, {bool viaVoice = false}) async => sent.add(raw);
}

String _day(Map<dynamic, dynamic> point) {
  final d = DateTime.parse(point['d'] as String);
  return '${d.day}/${d.month}';
}

void main() {
  final harness = ShellHarness();
  final l = zadL10nArabic;
  final asked = <int>[];

  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
  });
  setUp(() async {
    asked.clear();
    // The chat's recorder has no plugin under test.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.llfbandit.record/messages'),
          (_) async => null,
        );
    await harness.open();
    await harness.transactions.put(
      'seed',
      jsonEncode(<String, dynamic>{
        'id': 'seed',
        'user_id': 'user-1',
        'amount': 100,
        'title': 'سوق',
        'created_at': harness.now.toIso8601String(),
        'wallet': 'card',
        'txn_kind': 'expense',
        'is_expense': true,
      }),
    );
  });

  Future<void> open(
    WidgetTester tester,
    FutureOr<Object?> Function(int days) answer, {
    Size size = const Size(412, 3000),
    double textScale = 1,
    Widget home = const IntelligenceScreen(),
    _Chat? chat,
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = harness.container(
      'user-1',
      extra: [
        worldRpcProvider.overrideWithValue((fn, params) async {
          if (fn != 'zad_view_analysis') return null;
          final days = params!['p_days'] as int;
          asked.add(days);
          return await answer(days);
        }),
        if (chat != null) chatControllerProvider.overrideWith(() => chat),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: true,
              textScaler: TextScaler.linear(textScale),
            ),
            child: child!,
          ),
          home: home,
        ),
      ),
    );
    await _settle(tester);
  }

  Finder inHero(String text) => find.descendant(
    of: find.byType(AnalysisHero),
    matching: find.textContaining(text, findRichText: true),
  );

  Future<void> tapDay(WidgetTester tester, int index, int of) async {
    final box = tester.getRect(find.byType(AnalysisPlot));
    await tester.tapAt(
      Offset(box.left + (box.width - 54) / of * (index + 0.5), box.top + 60),
    );
    await _settle(tester);
  }

  testWidgets("the total is the answer's", (tester) async {
    await open(tester, (_) => _fixture('rich_7'));
    expect(asked, <int>[30]);
    expect(inHero('1,532'), findsOneWidget);
    expect(inHero('219 ج.م في اليوم'), findsOneWidget);
    final categories = find.byType(AnalysisCategories);
    await tester.scrollUntilVisible(
      categories,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.descendant(of: categories, matching: find.textContaining(' ج.م')),
      findsWidgets,
    );
    expect(find.text(l.brainCardAnalysisTitle), findsOneWidget);
    expect(find.byType(AnalysisHours), findsOneWidget);
  });

  testWidgets('a day picked shows its rows, and the arrows move it', (
    tester,
  ) async {
    final raw = _fixture('rich_7');
    final points = (raw['points'] as List).cast<Map<String, dynamic>>();
    await open(tester, (_) => raw);
    await tapDay(tester, 2, points.length);
    expect(inHero(_day(points[2])), findsOneWidget);
    expect(inHero(l.anHintPicked), findsOneWidget);
    for (final top in points[2]['top'] as List) {
      expect(inHero((top as Map)['t'] as String), findsWidgets);
    }

    // The plot's days run left to right, so Arabic does not mirror the arrows.
    final arrow = tester.element(find.byTooltip(l.anNext('no')));
    expect(Directionality.of(arrow), TextDirection.ltr);
    await tester.tap(find.byTooltip(l.anNext('no')));
    await _settle(tester);
    expect(inHero(_day(points[3])), findsOneWidget);
    await tester.tap(find.byTooltip(l.anPrev('no')));
    await _settle(tester);
    expect(inHero(_day(points[2])), findsOneWidget);

    // The same day again gives the whole period back.
    await tapDay(tester, 2, points.length);
    expect(inHero(l.anCaptionMonth), findsNothing);
    expect(inHero(l.anCaptionWeek), findsOneWidget);
  });

  testWidgets('«وريني الأيام دي» lights the days and unlights them', (
    tester,
  ) async {
    await open(tester, (_) => _fixture('rich_7'));
    await tester.tap(find.text(l.anShowDays).first);
    await _settle(tester);
    expect(find.text(l.anHintLit), findsOneWidget);
    expect(find.text(l.anResetPlot), findsOneWidget);
    await tester.tap(find.text(l.anResetPlot));
    await _settle(tester);
    expect(find.text(l.anHintLit), findsNothing);
  });

  testWidgets('a weekly habit says since when, and a nameless hour no name', (
    tester,
  ) async {
    final raw = _fixture('rich_30');
    final heat = raw['heat'] as Map<String, dynamic>;
    for (final cell in heat['cells'] as List) {
      (cell as Map<String, dynamic>)['top'] = kNoCategory;
    }
    await open(tester, (_) => raw);
    expect(find.text(l.anSince('6/11')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AnalysisHours),
        matching: find.textContaining('أكترها', findRichText: true),
      ),
      findsNothing,
    );
  });

  testWidgets('appointments with no task are the row, not a dash', (
    tester,
  ) async {
    final raw = _fixture('rich_30');
    (raw['totals'] as Map<String, dynamic>)['tasks'] = 0;
    await open(tester, (_) => raw);
    expect(inHero(l.anVisits(4)), findsOneWidget);
    expect(inHero('—'), findsNothing);
  });

  testWidgets('a period asks for its days and keeps the old page', (
    tester,
  ) async {
    final gate = Completer<void>();
    await open(tester, (days) async {
      if (days != 90) return _fixture('rich_7');
      await gate.future;
      return _fixture('rich_90');
    });
    await tester.tap(find.text(l.anPeriodQuarter));
    await tester.pump();
    await tester.pump();
    expect(asked, <int>[30, 90]);
    expect(inHero('1,532'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);

    gate.complete();
    await _settle(tester);
    expect(inHero('17,620'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('a fresh home shows what is needed first, and no hours', (
    tester,
  ) async {
    await open(tester, (_) => _fixture('fresh_30'));
    expect(find.text(l.anNeedsFirst), findsOneWidget);
    expect(find.byType(AnalysisHours), findsNothing);
    expect(
      tester.getTopLeft(find.byType(AnalysisNeeds)).dy,
      lessThan(tester.getTopLeft(find.byType(AnalysisCategories)).dy),
    );
  });

  testWidgets("no answer: the phone's own cards and a way to ask again", (
    tester,
  ) async {
    await open(tester, (_) => null);
    expect(find.text(l.anOffline), findsOneWidget);
    expect(find.byType(BrainPulseCard), findsOneWidget);
    expect(find.byType(AnalysisHero), findsNothing);
    expect(find.text(l.anReportsTitle), findsOneWidget);
    await tester.tap(find.text(l.anRetry));
    await _settle(tester);
    expect(asked.length, greaterThan(1));
  });

  testWidgets('a row opens its screen', (tester) async {
    final opened = <ZadWorld>[];
    final before = ZadScreens.worldScreen;
    ZadScreens.worldScreen = (w) =>
        (_) async => opened.add(w);
    addTearDown(() => ZadScreens.worldScreen = before);
    await open(tester, (_) => _fixture('rich_7'));
    await tester.tap(inHero(l.anAreaHouse));
    expect(opened, <ZadWorld>[ZadWorld.inv]);
  });

  testWidgets('«اسأل زاد» on a finding sends it and opens the chat', (
    tester,
  ) async {
    final card = ZadSlots.chatSectionCard;
    ZadSlots.chatSectionCard = ({required expanded, required onToggle}) =>
        const Text('the chat');
    addTearDown(() => ZadSlots.chatSectionCard = card);
    final chat = _Chat();
    await open(tester, (_) => _fixture('rich_30'), chat: chat);
    await tester.tap(find.text(l.anAskZad).first);
    await tester.pumpAndSettle();
    expect(chat.sent.single, startsWith('مصروف الخميس 3 مرات'));
    expect(find.text('the chat'), findsOneWidget);
  });

  testWidgets("the hub's card says the month and opens the page", (
    tester,
  ) async {
    const hub = Scaffold(
      body: Column(children: <Widget>[AnalysisPreviewCard()]),
    );
    await open(tester, (_) => _fixture('rich_30'), home: hub);
    expect(find.textContaining('6,324', findRichText: true), findsOneWidget);
    expect(find.text(l.anPillUp(5)), findsOneWidget);
    expect(find.text(l.anPeakTitle('الخميس')), findsOneWidget);
    await tester.tap(find.byType(AnalysisPreviewCard));
    await tester.pumpAndSettle();
    expect(find.byType(AnalysisHero), findsOneWidget);
    // The same answer: the page did not ask again.
    expect(asked, <int>[30]);
  });

  testWidgets("without an answer the hub's card is still a door", (
    tester,
  ) async {
    const hub = Scaffold(
      body: Column(children: <Widget>[AnalysisPreviewCard()]),
    );
    await open(tester, (_) => null, home: hub);
    expect(find.text(l.brainCardAnalysisBody), findsOneWidget);
    await tester.tap(find.byType(AnalysisPreviewCard));
    await _settle(tester);
    expect(find.byType(IntelligenceScreen), findsOneWidget);
  });

  testWidgets('zero change hides the pill in hero, preview and directly', (
    tester,
  ) async {
    final week = _fixture('rich_7');
    (week['totals'] as Map<String, dynamic>)['change_pct'] = 0;
    await open(tester, (_) => week);
    expect(find.byType(AnalysisChangePill), findsNothing);

    await tester.pumpWidget(const SizedBox());
    final month = _fixture('rich_30');
    (month['totals'] as Map<String, dynamic>)['change_pct'] = 0;
    const hub = Scaffold(
      body: Column(children: <Widget>[AnalysisPreviewCard()]),
    );
    await open(tester, (_) => month, home: hub);
    expect(find.byType(AnalysisChangePill), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await open(
      tester,
      (_) => null,
      home: const Scaffold(body: AnalysisChangePill(change: 0)),
    );
    expect(
      find.descendant(
        of: find.byType(AnalysisChangePill),
        matching: find.byType(Text),
      ),
      findsNothing,
    );
  });

  testWidgets('show days button is hidden when a finding has no days', (
    tester,
  ) async {
    final raw = _fixture('rich_7');
    final findings = (raw['findings'] as List).cast<Map<String, dynamic>>();
    findings[0]['days'] = <Object?>[];
    await open(tester, (_) => raw);
    // Only the two remaining findings carry days.
    expect(find.text(l.anShowDays), findsNWidgets(2));
    expect(find.text(l.anAskZad), findsNWidgets(3));
  });

  testWidgets('finding bars show up to 2 decimals only under 100', (
    tester,
  ) async {
    final raw = _fixture('rich_7');
    raw['findings'] = <Map<String, Object?>>[
      <String, Object?>{
        'id': 'price_rise',
        'link': <String>['house', 'money'],
        'days': <String>['2026-12-30'],
        'facts': <String, Object?>{
          'item': 'لبن',
          'now': 46.5,
          'was': 0.45,
          'change_pct': 100,
          'now_date': '2026-12-30',
          'was_date': '2026-12-20',
        },
      },
      <String, Object?>{
        'id': 'category_moved',
        'link': <String>['money'],
        'days': <String>['2026-12-30'],
        'facts': <String, Object?>{
          'category': 'المواصلات',
          'now': 125.75,
          'prev': 40.0,
          'change_pct': 214,
        },
      },
    ];
    await open(tester, (_) => raw);
    Finder inFindings(String text) => find.descendant(
      of: find.byType(AnalysisFindings),
      matching: find.text(text),
    );
    expect(inFindings('46.5'), findsOneWidget);
    expect(inFindings('0.45'), findsOneWidget);
    expect(inFindings('126'), findsOneWidget);
    expect(inFindings('40'), findsOneWidget);
  });

  for (final (size, scale) in <(Size, double)>[
    (const Size(360, 640), 1.3),
    (const Size(412, 915), 1),
  ]) {
    testWidgets('nothing overflows at ${size.width.round()} and $scale', (
      tester,
    ) async {
      for (final name in <String>['rich_7', 'rich_90', 'fresh_30']) {
        await tester.pumpWidget(const SizedBox());
        await open(tester, (_) => _fixture(name), size: size, textScale: scale);
        // Every part is painted once: an overflow is only reported then.
        for (var i = 0; i < 14; i++) {
          await tester.drag(
            find.byType(CustomScrollView),
            Offset(0, -size.height * 0.5),
          );
          await tester.pump();
        }
        expect(tester.takeException(), isNull, reason: name);
      }
    });
  }
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 200));
  }
}
