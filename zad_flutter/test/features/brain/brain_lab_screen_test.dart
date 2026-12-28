// The lab (E27d): three experiments on the server's numbers. Each says what
// the server said, has a real empty state, and never calls anything that
// moves money; the chore split asks the server and applies only on a tap.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/brain/data/brain_lab_remote.dart';
import 'package:zad/features/brain/domain/brain_lab.dart';
import 'package:zad/features/brain/presentation/brain_lab_screen.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/family_life.dart';

import '../../support/fonts.dart';
import '../../support/quiet_household.dart';

class _Lab implements BrainLabRemote {
  new({this.resilienceResult, this.basketResult, this.error});

  final ResilienceResult? resilienceResult;
  final BasketResult? basketResult;
  final Exception? error;
  final List<double> asked = <double>[];

  @override
  Future<ResilienceResult> resilience({
    double oneTimeCost = 0,
    double monthlyCost = 0,
    double monthlyIncomeChange = 0,
  }) async {
    asked.add(oneTimeCost);
    if (error != null) throw error!;
    return resilienceResult!;
  }

  @override
  Future<BasketResult> basket() async {
    if (error != null) throw error!;
    return basketResult!;
  }
}

class _Family extends FamilyController {
  new({required this.isAdmin});

  final bool isAdmin;

  @override
  FamilyView build() => FamilyView(
    userId: 'me',
    status: InFamily(
      Family(
        id: 'f1',
        inviteCode: 'ZAD-1',
        members: <FamilyMember>[
          FamilyMember(
            id: 'm1',
            userId: 'me',
            role: isAdmin ? FamilyRole.admin : FamilyRole.member,
            alias: 'أنا',
          ),
        ],
      ),
    ),
  );

  @override
  Future<void> refresh() async {}
}

class _Life extends FamilyLifeController {
  new(this.plan, {this.applyOk = true});

  final ChorePlan? plan;
  final bool applyOk;
  int applied = 0;

  @override
  FamilyLifeView build() => const FamilyLifeView(isLoading: false);

  @override
  Future<void> refresh() async {}

  @override
  Future<ChorePlan?> planChores() async => plan;

  @override
  Future<bool> applyChorePlan(ChorePlan plan) async {
    applied++;
    return applyOk;
  }
}

ResilienceResult _res(String verdict, {String? first, bool low = false}) =>
    ResilienceResult(
      currency: 'EGP',
      months: const <ResilienceMonth>[],
      verdict: verdict,
      confidenceLow: low,
      surplusNow: 1000,
      surplusAfter: -500,
      firstNegativeMonth: first,
      lowestMonth: '2027-02',
      lowestBalance: -4200,
      paybackMonths: 7,
      dailyCutNeeded: 17,
      thisMonthVerdict: 'heavy',
    );

void main() {
  late _Lab lab;
  late _Life life;

  setUpAll(loadZadFonts);

  Future<void> pump(
    WidgetTester tester,
    _Lab remote, {
    ChorePlan? plan,
    bool isAdmin = true,
    bool applyOk = true,
  }) async {
    lab = remote;
    life = _Life(plan, applyOk: applyOk);
    tester.view
      ..physicalSize = const Size(1080, 4800)
      ..devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          ...quietOrbOverrides,
          brainLabRemoteProvider.overrideWithValue(lab),
          familyControllerProvider.overrideWith(
            () => _Family(isAdmin: isAdmin),
          ),
          familyLifeControllerProvider.overrideWith(() => life),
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
          home: const BrainLabScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  testWidgets('the three experiments are there, with real touch targets', (
    tester,
  ) async {
    await pump(tester, _Lab());
    expect(find.text('معمل زاد'), findsOneWidget);
    expect(find.text('بيتك يستحمل؟'), findsOneWidget);
    expect(find.text('أرخص سلة'), findsOneWidget);
    expect(find.text('مين يعمل إيه'), findsOneWidget);
    for (final label in <String>['احسب', 'احسب من قايمتي', 'اقترح توزيع']) {
      expect(
        tester.getSize(find.widgetWithText(FilledButton, label)).height,
        greaterThanOrEqualTo(44),
      );
    }
  });

  testWidgets('resilience: needs an amount, then says the server verdict', (
    tester,
  ) async {
    await pump(
      tester,
      _Lab(
        resilienceResult: _res('not_affordable', first: '2027-01', low: true),
      ),
    );
    await tapText(tester, 'احسب');
    expect(find.text('اكتب مبلغ الأول'), findsOneWidget);
    expect(lab.asked, isEmpty);

    await tester.enterText(find.byType(TextField).first, '30000');
    await tapText(tester, 'احسب');
    expect(lab.asked, <double>[30000]);
    expect(find.text('مش هتستحمله: الرصيد هينزل تحت الصفر'), findsOneWidget);
    expect(find.text('الرصيد يبدأ ينزل تحت الصفر في 2027-01'), findsOneWidget);
    expect(find.text('أقل رصيد: -4,200 ج.م في 2027-02'), findsOneWidget);
    expect(find.text('الفايض الشهري يرجّعها في 7 شهر'), findsOneWidget);
    expect(
      find.text('محتاج توفّر 17 ج.م في اليوم عشان تتعادل'),
      findsOneWidget,
    );
    expect(find.text('التاريخ أقل من شهرين، فالتوقع تقريبي'), findsOneWidget);
  });

  testWidgets('resilience: no history is an honest empty state', (
    tester,
  ) async {
    await pump(
      tester,
      _Lab(
        resilienceResult: ResilienceResult.fromJson(const <String, dynamic>{
          'empty': 'no_history',
        }),
      ),
    );
    await tester.enterText(find.byType(TextField).last, '500');
    await tapText(tester, 'احسب');
    expect(find.text('لسه مفيش حركات كفاية'), findsOneWidget);
  });

  testWidgets('a minor is told the lab is for adults', (tester) async {
    await pump(tester, _Lab(error: const FunctionException(status: 403)));
    await tapText(tester, 'احسب من قايمتي');
    expect(find.text('المعمل للكبار بس'), findsOneWidget);
  });

  testWidgets('another failure says so', (tester) async {
    await pump(tester, _Lab(error: Exception('offline')));
    await tapText(tester, 'احسب من قايمتي');
    expect(find.text('الحساب ماتمش'), findsOneWidget);
  });

  testWidgets('basket: grouped by store with the total and the gaps', (
    tester,
  ) async {
    await pump(
      tester,
      _Lab(
        basketResult: BasketResult.fromJson(const <String, dynamic>{
          'currency': 'EGP',
          'lines': <Map<String, dynamic>>[
            <String, dynamic>{
              'item': 'رز',
              'store': 'كارفور',
              'qty': 2,
              'unit_price': 25,
              'cost': 50,
            },
            <String, dynamic>{
              'item': 'زيت',
              'store': 'أولاد رجب',
              'qty': 1,
              'unit_price': 60,
              'cost': 60,
            },
          ],
          'unavailable': <String>['زعفران'],
          'total': 110,
          'fees': 0,
          'fallback_reason': 'thin_price_data',
        }),
      ),
    );
    await tapText(tester, 'احسب من قايمتي');
    expect(find.text('كارفور'), findsOneWidget);
    expect(find.text('أولاد رجب'), findsOneWidget);
    expect(find.text('رز × 2: 50 ج.م'), findsOneWidget);
    expect(find.text('الإجمالي: 110 ج.م'), findsOneWidget);
    expect(find.text('مالقيناش سعر موثوق لـزعفران'), findsOneWidget);
    expect(
      find.text('الأسعار المتاحة قليلة، فالمقارنة تقريبية'),
      findsOneWidget,
    );
  });

  testWidgets('basket: an empty list and no trusted price are different', (
    tester,
  ) async {
    await pump(
      tester,
      _Lab(
        basketResult: BasketResult.fromJson(const <String, dynamic>{
          'empty': 'no_list',
        }),
      ),
    );
    await tapText(tester, 'احسب من قايمتي');
    expect(find.text('قايمة المشتريات فاضية'), findsOneWidget);

    await pump(
      tester,
      _Lab(
        basketResult: BasketResult.fromJson(const <String, dynamic>{
          'lines': <Object>[],
          'unavailable': <String>['رز'],
        }),
      ),
    );
    await tapText(tester, 'احسب من قايمتي');
    expect(find.text('مفيش أسعار موثوقة كفاية'), findsOneWidget);
  });

  testWidgets('chores: proposes, applies only on a tap, then points to undo', (
    tester,
  ) async {
    await pump(
      tester,
      _Lab(),
      plan: const ChorePlan(
        lines: <ChorePlanLine>[
          ChorePlanLine(
            choreId: 'c1',
            memberId: 'm1',
            title: 'غسيل المواعين',
            memberName: 'سارة',
            minutes: 20,
          ),
        ],
      ),
    );
    await tapText(tester, 'اقترح توزيع');
    expect(find.textContaining('غسيل المواعين: سارة'), findsOneWidget);
    expect(life.applied, 0);
    await tapText(tester, 'طبّق التوزيع');
    expect(life.applied, 1);
    expect(find.textContaining('قرارات تقدر ترجع فيها'), findsOneWidget);
  });

  testWidgets('chores: nobody in a family, nothing to split', (tester) async {
    await pump(tester, _Lab());
    await tapText(tester, 'اقترح توزيع');
    expect(
      find.text('التوزيع للعيلة. ضيف أفراد الأول من عيلتي.'),
      findsOneWidget,
    );
  });

  testWidgets('chores: non-admin hides apply and failed apply shows failure', (
    tester,
  ) async {
    const plan = ChorePlan(
      lines: <ChorePlanLine>[
        ChorePlanLine(
          choreId: 'c1',
          memberId: 'm1',
          title: 'غسيل المواعين',
          memberName: 'سارة',
          minutes: 20,
        ),
      ],
    );
    await pump(tester, _Lab(), plan: plan, isAdmin: false);
    await tapText(tester, 'اقترح توزيع');
    expect(find.textContaining('غسيل المواعين: سارة'), findsOneWidget);
    expect(find.text('طبّق التوزيع'), findsNothing);

    await pump(tester, _Lab(), plan: plan, applyOk: false);
    await tapText(tester, 'اقترح توزيع');
    await tapText(tester, 'طبّق التوزيع');
    expect(life.applied, 1);
    expect(find.text('التوزيع ماتطبّقش.'), findsOneWidget);
    expect(find.textContaining('قرارات تقدر ترجع فيها'), findsNothing);
  });
}
