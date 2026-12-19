// The parent's weekly report (E8.1): the scene in its three states and three
// locales, and the section in the kids tab: shown to a parent, hidden for a
// child, one card per child, earlier weeks folded.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/family_tabs.dart';
import 'package:zad/features/family/presentation/parent_report_scene.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/application/parent_digest_provider.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/data/parent_digest_remote.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/parent_digest.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';

import '../../support/quiet_household.dart';

final RegExp _emoji = RegExp(
  r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}]',
  unicode: true,
);

class _Remote implements ParentDigestRemote {
  const new(this.rows);

  final List<ParentDigest> rows;

  @override
  Future<List<ParentDigest>> fetchRecent() async => rows;
}

class _FamilyFake extends FamilyController {
  new(this.initial);

  final FamilyView initial;

  @override
  FamilyView build() => initial;
}

class _LifeFake extends FamilyLifeController {
  @override
  FamilyLifeView build() => const FamilyLifeView();

  @override
  Future<int> purchasePause(String familyId) async => 0;

  double? twoOk;

  @override
  Future<double?> twoOkAbove(String familyId) async => twoOk;

  @override
  Future<bool> setTwoOkAbove(double? amount) async {
    twoOk = amount;
    return true;
  }
}

const FamilyMember _dad = FamilyMember(
  id: 'm1',
  userId: 'me',
  role: FamilyRole.admin,
  alias: 'بابا',
);
const FamilyMember _sara = FamilyMember(
  id: 'm2',
  userId: 'sara',
  role: FamilyRole.child,
  alias: 'سارة',
);
const FamilyMember _omar = FamilyMember(
  id: 'm3',
  userId: 'omar',
  role: FamilyRole.child,
  alias: 'عمر',
);

ParentDigest _digest(
  String child,
  String week, {
  String? alias,
  double total = 120,
  int tx = 4,
  String? category = 'مواصلات',
  double? delta = 30,
  int exceeded = 0,
  String? summary = 'ملخص الأسبوع',
}) => ParentDigest(
  childUserId: child,
  childAlias: alias,
  weekStart: week,
  totalSpent: total,
  txCount: tx,
  topCategory: category,
  deltaVsPrevPct: delta,
  dailyLimitExceeded: exceeded,
  summaryText: summary,
);

late ZadLocalStore _store;

Future<void> _pumpScene(
  WidgetTester tester,
  ParentReportPhase phase, {
  Locale locale = const Locale('ar'),
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: quietOrbOverrides,
      child: MaterialApp(
        locale: locale,
        supportedLocales: ZadL10n.supportedLocales,
        localizationsDelegates: ZadL10n.localizationsDelegates,
        home: Scaffold(
          body: Center(
            child: SizedBox(width: 280, child: ParentReportScene(phase: phase)),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _pumpTab(
  WidgetTester tester, {
  required String viewer,
  required List<ParentDigest> rows,
  List<FamilyMember> kids = const <FamilyMember>[_sara],
  Locale locale = const Locale('ar'),
}) async {
  final family = Family(
    id: 'f1',
    inviteCode: 'ZAD-1',
    members: <FamilyMember>[_dad, ...kids],
  );
  await tester.binding.setSurfaceSize(const Size(400, 1400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...quietOrbOverrides,
        supabaseClientProvider.overrideWithValue(quietSupabase),
        localStoreProvider.overrideWithValue(_store),
        familyControllerProvider.overrideWith(
          () =>
              _FamilyFake(FamilyView(status: InFamily(family), userId: viewer)),
        ),
        familyLifeControllerProvider.overrideWith(_LifeFake.new),
        parentDigestRemoteProvider.overrideWithValue(_Remote(rows)),
      ],
      child: MaterialApp(
        locale: locale,
        supportedLocales: ZadL10n.supportedLocales,
        localizationsDelegates: ZadL10n.localizationsDelegates,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: Scaffold(
          body: CustomScrollView(
            slivers: <Widget>[FamilyKidsTab(family: family)],
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  late Directory dir;

  // Opened outside testWidgets: a Hive write under the fake clock never ends.
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zad_parent_report_test');
    Hive.init(dir.path);
    _store = await ZadLocalStore.open();
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  group('scene', () {
    testWidgets('waiting, empty and ready: ar, ar_SA, en', (tester) async {
      await _pumpScene(tester, ParentReportPhase.waiting);
      expect(find.text('بجيب تقارير الأسبوع…'), findsOneWidget);
      await _pumpScene(
        tester,
        ParentReportPhase.waiting,
        locale: const Locale('ar', 'SA'),
      );
      expect(find.text('أجيب تقارير الأسبوع…'), findsOneWidget);
      await _pumpScene(
        tester,
        ParentReportPhase.empty,
        locale: const Locale('en'),
      );
      expect(find.textContaining('No report yet'), findsOneWidget);
      await _pumpScene(tester, ParentReportPhase.empty);
      expect(find.textContaining('لسه مفيش تقرير'), findsOneWidget);
      await _pumpScene(tester, ParentReportPhase.ready);
      expect(find.text('تقارير الأسبوع جاهزة.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('no emoji, no ad, RTL: the orb leads on the right', (
      tester,
    ) async {
      for (final phase in ParentReportPhase.values) {
        await _pumpScene(tester, phase);
        final text = tester
            .widget<Text>(
              find.descendant(
                of: find.byKey(
                  ValueKey<String>('parent-report-scene-${phase.name}'),
                ),
                matching: find.byType(Text),
              ),
            )
            .data!;
        expect(_emoji.hasMatch(text), isFalse);
      }
      expect(find.byKey(const ValueKey<String>('zad-scene-ad')), findsNothing);
      final orb = tester.getCenter(find.byType(CompanionOrb));
      final text = tester.getCenter(find.byType(Text));
      expect(orb.dx, greaterThan(text.dx));
    });
  });

  group('section', () {
    testWidgets('a parent with no report yet sees the empty scene', (
      tester,
    ) async {
      await _pumpTab(tester, viewer: 'me', rows: const <ParentDigest>[]);
      expect(
        find.byKey(const ValueKey<String>('parent-report-section')),
        findsOneWidget,
      );
      expect(find.text('تقرير الأسبوع'), findsOneWidget);
      expect(find.textContaining('لسه مفيش تقرير'), findsOneWidget);
    });

    testWidgets('a parent sees the child card with every figure', (
      tester,
    ) async {
      await _pumpTab(
        tester,
        viewer: 'me',
        rows: <ParentDigest>[_digest('sara', '2026-11-23', exceeded: 2)],
      );
      expect(find.text('سارة'), findsWidgets);
      expect(find.text('ملخص الأسبوع'), findsOneWidget);
      expect(find.textContaining('120'), findsOneWidget);
      expect(find.textContaining('4 عملية'), findsOneWidget);
      expect(find.text('أعلى فئة: مواصلات'), findsOneWidget);
      expect(find.text('أكتر بـ30% من الأسبوع اللي فات'), findsOneWidget);
      expect(find.text('تعدّى الحد اليومي 2 يوم'), findsOneWidget);
      expect(find.text('أسبوع 2026-11-23'), findsOneWidget);
    });

    testWidgets('a drop is calm, null delta and null fields are quiet', (
      tester,
    ) async {
      await _pumpTab(
        tester,
        viewer: 'me',
        rows: <ParentDigest>[
          _digest('sara', '2026-11-23', delta: -15),
          _digest(
            'omar',
            '2026-11-23',
            delta: null,
            category: null,
            summary: null,
          ),
        ],
        kids: const <FamilyMember>[_sara, _omar],
      );
      expect(find.text('أقل بـ15% من الأسبوع اللي فات'), findsOneWidget);
      expect(find.text('مفيش أسبوع قبله للمقارنة'), findsOneWidget);
      expect(find.textContaining('أعلى فئة'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('parent-report-sara-2026-11-23')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('parent-report-omar-2026-11-23')),
        findsOneWidget,
      );
    });

    testWidgets('latest week per child on top, earlier weeks folded', (
      tester,
    ) async {
      await _pumpTab(
        tester,
        viewer: 'me',
        rows: <ParentDigest>[
          _digest('sara', '2026-11-23', summary: 'الأحدث'),
          _digest('sara', '2026-11-16', summary: 'الأقدم'),
        ],
      );
      expect(find.text('الأحدث'), findsOneWidget);
      expect(find.text('الأقدم'), findsNothing);
      expect(find.text('أسابيع سابقة'), findsOneWidget);
      await tester.tap(find.text('أسابيع سابقة'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        find.byKey(const ValueKey<String>('parent-report-sara-2026-11-16')),
        findsOneWidget,
      );
    });

    testWidgets('english', (tester) async {
      await _pumpTab(
        tester,
        viewer: 'me',
        rows: <ParentDigest>[_digest('sara', '2026-11-23', exceeded: 1)],
        locale: const Locale('en'),
      );
      expect(find.text('Weekly report'), findsOneWidget);
      expect(find.text('30% more than last week'), findsOneWidget);
      expect(find.text('Went over the daily limit on 1 day'), findsOneWidget);
    });

    testWidgets('a child account never sees it', (tester) async {
      await _pumpTab(
        tester,
        viewer: 'sara',
        rows: <ParentDigest>[_digest('sara', '2026-11-23')],
      );
      expect(
        find.byKey(const ValueKey<String>('parent-report-section')),
        findsNothing,
      );
      expect(find.text('ملخص الأسبوع'), findsNothing);
    });
  });

  testWidgets('a parent sets the two-approvals amount and turns it off', (
    tester,
  ) async {
    await _pumpTab(tester, viewer: 'me', rows: const <ParentDigest>[]);
    await tester.pump(const Duration(milliseconds: 500));
    final tile = find.byKey(const ValueKey<String>('two-ok-tile'));
    final life = ProviderScope.containerOf(
      tester.element(tile),
    ).read(familyLifeControllerProvider.notifier) as _LifeFake;

    Future<void> open() async {
      await tester.ensureVisible(tile);
      await tester.tap(tile);
      await tester.pump(const Duration(milliseconds: 500));
    }

    await open();
    await tester.enterText(find.byType(TextField).last, '0');
    await tester.tap(find.text('حفظ'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(life.twoOk, isNull, reason: 'zero is not an amount');
    await tester.enterText(find.byType(TextField).last, '500');
    await tester.tap(find.text('حفظ'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(life.twoOk, 500);
    expect(
      find.descendant(of: tile, matching: find.textContaining('500')),
      findsOneWidget,
    );

    await open();
    await tester.tap(find.text('اقفل القاعدة'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(life.twoOk, isNull);
  });

  testWidgets('a child does not see the two-approvals setting', (tester) async {
    await _pumpTab(tester, viewer: 'sara', rows: const <ParentDigest>[]);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const ValueKey<String>('two-ok-tile')), findsNothing);
  });
}
