// The signals page (E15): the server's numbers with their source, an honest
// empty state per section, a failed channel that does not pose as empty, a
// minor refused, and "add to the list" that can be taken back.

// A fixture that overrides one key of a shared map cannot be const.
// ignore_for_file: prefer_const_literals_to_create_immutables

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/brain/application/agent_actions_controller.dart';
import 'package:zad/features/brain/data/agent_actions_repository.dart';
import 'package:zad/features/brain/data/stock_signals_remote.dart';
import 'package:zad/features/brain/domain/agent_action.dart';
import 'package:zad/features/brain/domain/stock_signals.dart';
import 'package:zad/features/brain/presentation/stock_signals_screen.dart';

import '../../support/fonts.dart';
import '../../support/quiet_household.dart';

class _Remote implements StockSignalsRemote {
  new({this.signals, this.error, this.added});

  final StockSignals? signals;
  final Exception? error;
  final SuggestionAdded? added;
  final List<String> adds = <String>[];

  @override
  Future<StockSignals> fetch() async {
    if (error != null) throw error!;
    return signals!;
  }

  @override
  Future<SuggestionAdded?> addToList(String itemName) async {
    adds.add(itemName);
    return added;
  }
}

class _Repo implements AgentActionsRepository {
  final List<String> undone = <String>[];

  @override
  Future<UndoOutcome> undo(AgentAction action) async {
    undone.add(action.id);
    return const Undone('zad_shopping_list');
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

const Map<String, dynamic> _full = <String, dynamic>{
  'ok': true,
  'currency': 'EGP',
  'stock': <Map<String, dynamic>>[
    <String, dynamic>{
      'name': 'عيش',
      'status': 'out',
      'necessity': 'essential',
      'source': 'الكمية صفر في المخزن',
    },
    <String, dynamic>{
      'name': 'شوكولاتة',
      'status': 'soon',
      'necessity': 'regular',
      'source': 'دورة الشرا ٢١ يوم (تقدير من نوع الصنف)، وآخر شرا من ١٨ يوم',
    },
  ],
  'medicine': <Map<String, dynamic>>[
    <String, dynamic>{
      'name': 'دوا سكر',
      'status': 'soon',
      'days_left': 2,
      'source': '٥ وحدة ÷ ٢ في اليوم (جرعات اليوم × وحدات الجرعة)',
    },
    <String, dynamic>{
      'name': 'مسكن',
      'status': 'as_needed',
      'days_left': null,
      'source': 'من غير جدول جرعات',
    },
  ],
  'trends': <Map<String, dynamic>>[
    <String, dynamic>{
      'item': 'لبن',
      'count': 20,
      'baseline': 2.1,
      'houses': 8,
      'source': '٨ بيوت، مقابل ~٢٫١ في العادة',
    },
  ],
  'audience': <Map<String, dynamic>>[
    <String, dynamic>{
      'item': 'عيش',
      'store': 'كارفور',
      'prob_pct': 82,
      'source': 'ملاحظات الجمهور آخر ٩٠ يوم',
    },
  ],
  'price_rises': <Map<String, dynamic>>[
    <String, dynamic>{
      'item': 'زيت',
      'recent': 70,
      'before': 50,
      'pct': 40,
      'recent_n': 3,
      'before_n': 4,
    },
  ],
  'bills': <Map<String, dynamic>>[
    <String, dynamic>{
      'label': 'الكهربا',
      'month': '2026-12',
      'amount': 300,
      'last_year': 200,
      'pct_vs_last_year': 50,
    },
    <String, dynamic>{
      'label': 'الغاز',
      'month': '2026-12',
      'amount': 80,
      'last_year': null,
      'pct_vs_last_year': null,
    },
  ],
  'suggestions': <Map<String, dynamic>>[
    <String, dynamic>{
      'name': 'دوا سكر',
      'reason': 'medicine_soon',
      'essential': true,
    },
    <String, dynamic>{
      'name': 'لبن',
      'reason': 'soon',
      'essential': false,
      'staple': true,
      'source': 'بتشتريه كل ٧ يوم تقريباً، وآخر مرة من ٨ يوم',
    },
    <String, dynamic>{'name': 'عيش', 'reason': 'out', 'essential': true},
  ],
  'suggestions_deferred': 2,
  'suggestion_budget': 3,
  'unavailable': <String>[],
};

const Map<String, dynamic> _empty = <String, dynamic>{
  'ok': true,
  'currency': 'EGP',
  'stock': <dynamic>[],
  'medicine': <dynamic>[],
  'trends': <dynamic>[],
  'audience': <dynamic>[],
  'price_rises': <dynamic>[],
  'bills': <dynamic>[],
  'suggestions': <dynamic>[],
  'suggestions_deferred': 0,
  'suggestion_budget': 3,
  'unavailable': <String>[],
};

void main() {
  late _Remote remote;
  late _Repo repo;
  late _Actions actions;

  setUpAll(loadZadFonts);

  Future<void> pump(WidgetTester tester, _Remote r) async {
    remote = r;
    repo = _Repo();
    actions = _Actions();
    tester.view
      ..physicalSize = const Size(1080, 9000)
      ..devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...quietOrbOverrides,
          stockSignalsRemoteProvider.overrideWithValue(remote),
          agentActionsRepositoryProvider.overrideWithValue(repo),
          agentActionsControllerProvider.overrideWith(() => actions),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: const StockSignalsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  test('parsing keeps what the server said and drops rows with no name', () {
    final s = StockSignals.fromJson(<String, dynamic>{
      ..._full,
      'stock': <dynamic>[
        <String, dynamic>{'name': '', 'status': 'out'},
        'junk',
        <String, dynamic>{
          'name': 'رز',
          'status': 'soon',
          'necessity': 'regular',
        },
      ],
      'unavailable': <String>['trends'],
    });
    expect(s.stock.map((i) => i.name), <String>['رز']);
    expect(s.stock.single.essential, isFalse);
    expect(s.failed('trends'), isTrue);
    expect(s.failed('bills'), isFalse);
    expect(s.medicine.last.daysLeft, isNull);
    expect(s.bills.last.lastYear, isNull);
  });

  test('a refused add parses to null; an already-on-list add has no undo', () {
    expect(SuggestionAdded.tryParse(<String, dynamic>{'ok': false}), isNull);
    final already = SuggestionAdded.tryParse(<String, dynamic>{
      'ok': true,
      'already': true,
    });
    expect(already!.already, isTrue);
    expect(already.actionId, isNull);
  });

  testWidgets('every number is shown with its source', (tester) async {
    await pump(tester, _Remote(signals: StockSignals.fromJson(_full)));
    expect(find.text('أرقام بيتك'), findsOneWidget);
    // stock: status, necessity, and what the verdict was computed from
    expect(find.text('الكمية صفر في المخزن'), findsOneWidget);
    // E33-1: a staple suggestion says why
    expect(
      find.text('بتشتريه كل ٧ يوم تقريباً، وآخر مرة من ٨ يوم'),
      findsOneWidget,
    );
    expect(
      find.text('دورة الشرا ٢١ يوم (تقدير من نوع الصنف)، وآخر شرا من ١٨ يوم'),
      findsOneWidget,
    );
    expect(find.text('ضروري'), findsWidgets);
    expect(find.text('عادي'), findsWidgets);
    // medicine by dose, and the as-needed one without a forecast
    expect(find.text('يكفي 2 يوم'), findsOneWidget);
    expect(
      find.text('٥ وحدة ÷ ٢ في اليوم (جرعات اليوم × وحدات الجرعة)'),
      findsOneWidget,
    );
    expect(find.text('من غير توقع'), findsOneWidget);
    // trend, audience, price rise, bills
    expect(find.text('لبن: 20 مرة النهارده'), findsOneWidget);
    expect(find.text('٨ بيوت، مقابل ~٢٫١ في العادة'), findsOneWidget);
    expect(find.text('عيش: كارفور بنسبة 82٪'), findsOneWidget);
    expect(find.text('زيت: +40٪ (50 EGP ← 70 EGP)'), findsOneWidget);
    expect(
      find.text('من 3 ملاحظات حديثة و4 قبلها (٣ على الأقل في كل جهة)'),
      findsOneWidget,
    );
    expect(find.text('الكهربا 2026-12: 300 EGP'), findsOneWidget);
    expect(find.text('نفس الشهر السنة اللي فاتت 200 EGP: 50٪'), findsOneWidget);
    // a bill with no last year says so instead of guessing
    expect(
      find.text('مفيش فاتورة من نفس الشهر السنة اللي فاتت نقارن بيها.'),
      findsOneWidget,
    );
    // the attention budget: what it held back is said
    expect(find.text('2 اقتراح مستني لبعدين عشان ما نزعجكش'), findsOneWidget);
  });

  testWidgets('nothing to show is said per section, not left blank', (
    tester,
  ) async {
    await pump(tester, _Remote(signals: StockSignals.fromJson(_empty)));
    for (final text in <String>[
      'مفيش اقتراح النهارده: مفيش حاجة ناقصة.',
      'كل أصناف المخزن موجودة. مفيش حاجة قربت تخلص.',
      'رصيد كل أدويتك يكفي أكتر من أسبوع.',
      'مفيش قفزة في الشرا النهارده.',
      'لسه مفيش ملاحظات كفاية عن الأصناف الناقصة عندك.',
      'مفيش صنف سعره طلع بوضوح.',
      'مفيش فاتورة مرفق الشهر ده أو اللي فات.',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
  });

  testWidgets('a channel that failed to read does not pose as empty', (
    tester,
  ) async {
    await pump(
      tester,
      _Remote(
        signals: StockSignals.fromJson(<String, dynamic>{
          ..._empty,
          'unavailable': <String>['trends', 'bills'],
        }),
      ),
    );
    expect(find.text('مفيش قفزة في الشرا النهارده.'), findsNothing);
    expect(find.text('مفيش فاتورة مرفق الشهر ده أو اللي فات.'), findsNothing);
    expect(find.textContaining('ماتقراش دلوقتي'), findsNWidgets(2));
    expect(find.text('مفيش صنف سعره طلع بوضوح.'), findsOneWidget);
  });

  testWidgets('a minor is told these numbers are for adults', (tester) async {
    await pump(tester, _Remote(error: const FunctionException(status: 403)));
    expect(find.text('الأرقام دي للكبار بس'), findsOneWidget);
    expect(find.text('جرّب تاني'), findsNothing);
  });

  testWidgets('another failure offers a retry', (tester) async {
    await pump(tester, _Remote(error: Exception('offline')));
    expect(find.text('الأرقام ماجتش'), findsOneWidget);
    expect(
      tester.getSize(find.widgetWithText(FilledButton, 'جرّب تاني')).height,
      greaterThanOrEqualTo(44),
    );
  });

  testWidgets('add to the list is a tap, then it can be taken back', (
    tester,
  ) async {
    await pump(
      tester,
      _Remote(
        signals: StockSignals.fromJson(_full),
        added: const SuggestionAdded(already: false, actionId: 'act-1'),
      ),
    );
    final add = find.widgetWithText(FilledButton, 'ضيفه للقايمة').last;
    expect(tester.getSize(add).height, greaterThanOrEqualTo(44));
    await tester.ensureVisible(add);
    await tester.pumpAndSettle();
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(remote.adds, <String>['عيش']);
    expect(find.text('ضفت عيش للقايمة'), findsOneWidget);
    expect(find.text('على القايمة'), findsOneWidget);

    await tester.tap(find.text('تراجع'));
    await tester.pumpAndSettle();
    expect(repo.undone, <String>['act-1']);
    expect(actions.touched, <String?>['zad_shopping_list']);
    expect(find.text('شلت عيش من القايمة'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'ضيفه للقايمة'), findsNWidgets(3));
  });

  testWidgets('an item already on the list offers no undo', (tester) async {
    await pump(
      tester,
      _Remote(
        signals: StockSignals.fromJson(_full),
        added: const SuggestionAdded(already: true),
      ),
    );
    final add = find.widgetWithText(FilledButton, 'ضيفه للقايمة').first;
    await tester.ensureVisible(add);
    await tester.pumpAndSettle();
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(find.text('دوا سكر على القايمة أصلاً'), findsOneWidget);
    expect(find.text('تراجع'), findsNothing);
  });

  testWidgets('a refused add says so and writes nothing on screen', (
    tester,
  ) async {
    await pump(tester, _Remote(signals: StockSignals.fromJson(_full)));
    final add = find.widgetWithText(FilledButton, 'ضيفه للقايمة').first;
    await tester.ensureVisible(add);
    await tester.pumpAndSettle();
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(find.text('ماقدرتش أضيفه. جرّب تاني.'), findsOneWidget);
    expect(find.text('على القايمة'), findsNothing);
  });
}
