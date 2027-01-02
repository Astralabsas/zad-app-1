// Zado rests in the lane the bottom bar leaves him: on no tab does he, or a
// bubble of his, stand on a sum of money or on anything tappable.

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/app/shell/four_tab_map.dart';
import 'package:zad/app/shell/last_tab.dart';
import 'package:zad/app/shell/zad_pet_dock.dart';
import 'package:zad/app/zad_shell.dart';
import 'package:zad/core/design/zad_look.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/appointments/presentation/appointments_screen.dart';
import 'package:zad/features/documents/presentation/documents_screen.dart';
import 'package:zad/shared/companion/application/go_bubble.dart';
import 'package:zad/shared/companion/application/pet_stage_provider.dart';
import 'package:zad/shared/companion/presentation/companion_pet.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/quota/application/attempts_balance_provider.dart';
import 'package:zad/shared/quota/domain/attempts_balance.dart';

import '../support/fonts.dart';
import '../support/shell_harness.dart';

class _Family extends FamilyController {
  @override
  FamilyView build() => const FamilyView(
    status: InFamily(
      Family(
        id: 'f1',
        inviteCode: 'ZAD-1A2B3C4D5E',
        members: <FamilyMember>[
          FamilyMember(
            id: 'm1',
            userId: 'user-1',
            role: FamilyRole.admin,
            alias: 'بابا',
          ),
          FamilyMember(
            id: 'm2',
            userId: 'kid',
            role: FamilyRole.child,
            alias: 'سارة',
          ),
        ],
      ),
    ),
    userId: 'user-1',
  );
  @override
  Future<void> refresh() async {}
}

class _Life extends FamilyLifeController {
  @override
  FamilyLifeView build() => const FamilyLifeView(isLoading: false);
  @override
  Future<void> refresh() async {}
}

final RegExp _digit = RegExp('[0-9٠-٩]');

// Any figure and anything that takes a tap.
bool _figureOrTappable(Widget w) => switch (w) {
  RichText() => _digit.hasMatch(w.text.toPlainText()),
  ButtonStyleButton() || IconButton() => true,
  InkResponse() => w.onTap != null || w.onLongPress != null,
  GestureDetector() => w.onTap != null,
  _ => false,
};

// The part of [box] that is drawn: what a list has scrolled out of its view
// is still in the tree, but nobody sees or touches it.
Rect _seen(RenderBox box) {
  var rect = box.localToGlobal(Offset.zero) & box.size;
  for (RenderObject child = box; child.parent != null; child = child.parent!) {
    final parent = child.parent!;
    final clip = parent.describeApproximatePaintClip(child);
    if (clip == null) continue;
    rect = rect.intersect(
      MatrixUtils.transformRect(parent.getTransformTo(null), clip),
    );
  }
  return rect;
}

void main() {
  final harness = ShellHarness();

  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
    await initializeDateFormatting('tr');
  });
  setUp(harness.open);

  bool money(Widget w) => switch (w.key) {
    ValueKey<String>(:final value) =>
      value == 'budget-amount' ||
          value.startsWith('budget-figure-') ||
          value == 'house-plate-office',
    _ => false,
  };

  for (final (tab, family) in const <(ZadNavDestination, bool)>[
    (ZadNavDestination.home, false),
    (ZadNavDestination.money, false),
    (ZadNavDestination.inventory, false),
    (ZadNavDestination.family, false),
    (ZadNavDestination.family, true),
  ]) {
    for (final look in ZadLook.values) {
      for (final size in const <Size>[Size(360, 800), Size(412, 915)]) {
        for (final lang in const <String>['ar', 'en', 'tr']) {
          testWidgets('${tab.name}${family ? ' joined' : ''} ${look.name} '
              '${size.width.toInt()} $lang', (tester) async {
            await loadZadFonts();
            tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
              const MethodChannel('zad/app'),
              (_) async => true,
            );
            tester.view
              ..physicalSize = size
              ..devicePixelRatio = 1;
            addTearDown(tester.view.reset);
            await tester.runAsync(() async {
              await harness.deviceBox.put('zad_look', look.name);
              await harness.deviceBox.delete(CompanionHeaderPet.micHintKey);
              await harness.deviceBox.delete('go_bubble_day');
              await saveLastTab(harness.deviceBox, tab, harness.now);
            });
            CompanionHeaderPet.resetNudge();
            // A balance, so the header's attempts chip is really on screen.
            final root = harness.container(
              'user-1',
              extra: [
                attemptsBalanceProvider.overrideWith(
                  (ref) async => const AttemptsBalance(
                    tier: 'free',
                    left: 3,
                    perCycle: 5,
                    nextRefillAt: null,
                    adsEnabled: true,
                  ),
                ),
              ],
            );
            addTearDown(root.dispose);
            // The harness's own family override cannot be given twice.
            final container = family
                ? ProviderContainer(
                    parent: root,
                    overrides: [
                      familyControllerProvider.overrideWith(_Family.new),
                      familyLifeControllerProvider.overrideWith(_Life.new),
                    ],
                  )
                : root;
            if (family) addTearDown(container.dispose);
            final navigator = GlobalKey<NavigatorState>();
            await tester.pumpWidget(
              UncontrolledProviderScope(
                container: container,
                child: MaterialApp(
                  theme: ZadTheme.light(),
                  locale: Locale(lang),
                  supportedLocales: ZadL10n.supportedLocales,
                  localizationsDelegates: ZadL10n.localizationsDelegates,
                  navigatorKey: navigator,
                  navigatorObservers: <NavigatorObserver>[
                    container.read(petStageProvider).observer,
                  ],
                  builder: (_, child) =>
                      ZadPetDock(navigatorKey: navigator, child: child!),
                  home: const ZadShell(),
                ),
              ),
            );
            // The «تعالى نروح» pointer too: on, it opens with the mic's word.
            container.read(goBubbleProvider);
            for (var i = 0; i < 4; i++) {
              await tester.pump(const Duration(milliseconds: 500));
            }

            expect(
              find.byKey(const ValueKey<String>('attempts-chip')),
              findsOneWidget,
            );

            final screen = Offset.zero & size;
            // Everything under [mine] that is money or takes a tap.
            ({List<String> money, List<String> taps}) under(Rect mine) {
              final found = (money: <String>[], taps: <String>[]);
              for (final (isMoney, finder) in <(bool, Finder)>[
                (true, find.byWidgetPredicate(money)),
                (false, find.byWidgetPredicate(_figureOrTappable)),
              ]) {
                for (final element in finder.evaluate()) {
                  // Zado's own bubbles are buttons too.
                  var own = false;
                  element.visitAncestorElements((a) {
                    own =
                        a.widget is CompanionFloatingPet ||
                        a.widget.key ==
                            const ValueKey<String>('pet-header-bubble');
                    return !own;
                  });
                  if (own) continue;
                  final box = element.renderObject! as RenderBox;
                  final rect = _seen(box);
                  if (!rect.overlaps(mine)) continue;
                  final w = element.widget;
                  final what = w is RichText ? w.text.toPlainText() : '';
                  (isMoney || w is RichText ? found.money : found.taps).add(
                    '${w.runtimeType} ${w.key ?? ''} $what $rect',
                  );
                }
              }
              return found;
            }

            final pet = tester.getRect(
              find.byKey(const ValueKey<String>('pet-floating-drag')),
            );
            // Flush on the end edge counts as on screen.
            expect(screen.expandToInclude(pet), screen, reason: 'pet');
            final onPet = under(pet);
            final hits = <String>[
              for (final h in <String>[...onPet.money, ...onPet.taps])
                'pet $pet on $h',
            ];

            // The mic's word first, then (once it has gone) the pointer.
            for (final key in <String>['pet-header-bubble', 'go-bubble']) {
              final rect = tester.getRect(find.byKey(ValueKey<String>(key)));
              expect(screen.expandToInclude(rect), screen, reason: key);
              expect(rect.bottom, lessThanOrEqualTo(pet.top), reason: key);
              final on = under(rect);
              hits.addAll(
                <String>[
                  ...on.money,
                  ...on.taps,
                ].map((h) => '$key $rect on $h'),
              );
              for (var i = 0; i < 12; i++) {
                await tester.pump(const Duration(milliseconds: 500));
              }
            }

            // The bar: each tab a whole touch, its name whole and inside it.
            final widths = <String>[];
            for (final t in fourTabOrder) {
              final item = find.byKey(ValueKey<String>('tab-${t.name}'));
              final box = tester.getRect(item);
              final label = find.descendant(
                of: item,
                matching: find.byType(RichText),
              );
              final text = tester.renderObject<RenderParagraph>(label.last);
              final drawn = MatrixUtils.transformRect(
                text.getTransformTo(null),
                Offset.zero & text.size,
              );
              widths.add(
                '${t.name}=${box.width.toStringAsFixed(1)}'
                '@${(drawn.width / text.size.width).toStringAsFixed(2)}',
              );
              expect(box.width, greaterThanOrEqualTo(48), reason: t.name);
              expect(text.didExceedMaxLines, isFalse, reason: t.name);
              expect(drawn.left, greaterThanOrEqualTo(box.left - 0.5));
              expect(drawn.right, lessThanOrEqualTo(box.right + 0.5));
              expect(pet.overlaps(box), isFalse, reason: t.name);
            }
            debugPrint('BAR ${size.width.toInt()} $lang ${widths.join(' ')}');
            expect(hits, isEmpty, reason: hits.join('\n'));

            await tester.pumpWidget(const SizedBox());
            await tester.pump(const Duration(seconds: 10));
          });
        }
      }
    }
  }

  // 360x800, Arabic, the default look: the shell with the pet over it.
  Future<(ProviderContainer, GlobalKey<NavigatorState>)> open(
    WidgetTester tester, {
    Map<String, String> kept = const <String, String>{},
  }) async {
    await loadZadFonts();
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('zad/app'),
      (_) async => true,
    );
    tester.view
      ..physicalSize = const Size(360, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await harness.deviceBox.delete('zad_look');
      await harness.deviceBox.delete(CompanionHeaderPet.micHintKey);
      await harness.deviceBox.delete('go_bubble_day');
      for (final e in kept.entries) {
        await harness.deviceBox.put(e.key, e.value);
      }
      await saveLastTab(harness.deviceBox, ZadNavDestination.home, harness.now);
    });
    CompanionHeaderPet.resetNudge();
    final container = harness.container('user-1');
    addTearDown(container.dispose);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          navigatorKey: navigator,
          navigatorObservers: <NavigatorObserver>[
            container.read(petStageProvider).observer,
          ],
          builder: (_, child) =>
              ZadPetDock(navigatorKey: navigator, child: child!),
          home: const ZadShell(),
        ),
      ),
    );
    container.read(goBubbleProvider);
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    return (container, navigator);
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  }

  const petKey = ValueKey<String>('pet-floating-drag');
  // Where he rests on that screen, read right to left: the bottom left.
  const lane = Rect.fromLTWH(0, 800 - 6 - 68, 68, 68);

  Future<void> dragBy(WidgetTester tester, Offset by) async {
    await tester.drag(find.byKey(petKey), by);
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
  }

  testWidgets('dragged out and dropped back by the lane, he rests again', (
    tester,
  ) async {
    await open(tester);
    expect(tester.getRect(find.byKey(petKey)), lane);

    await dragBy(tester, const Offset(40, -300));
    final out = tester.getRect(find.byKey(petKey));
    expect(out.width, 90);
    expect(out.bottom, lessThan(600));
    expect(harness.deviceBox.get(CompanionFloatingPet.positionKey), isNotNull);

    // Back down to within reach of the lane's centre.
    await dragBy(tester, lane.center + const Offset(20, 0) - out.center);
    expect(tester.getRect(find.byKey(petKey)), lane);
    expect(harness.deviceBox.get(CompanionFloatingPet.positionKey), isNull);
    await leave(tester);
  });

  testWidgets('a spot saved before the lane starts at rest in it', (
    tester,
  ) async {
    await open(
      tester,
      kept: <String, String>{'pet_float_position': '1.000,0.400'},
    );
    expect(tester.getRect(find.byKey(petKey)), lane);
    await leave(tester);
  });

  for (final (name, page) in const <(String, Widget)>[
    ('appointments', AppointmentsScreen()),
    ('documents', DocumentsScreen()),
  ]) {
    testWidgets('pushed $name: nothing of his stands on its buttons', (
      tester,
    ) async {
      final (_, navigator) = await open(tester);
      navigator.currentState!.push<void>(
        MaterialPageRoute<void>(builder: (_) => page),
      );
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
      // The page's own row reaches into the lane, so he is not drawn there.
      final buttons = <Rect>[
        for (final key in <String>['page-camera', 'page-voice', 'page-add'])
          for (final e in find.byKey(ValueKey<String>(key)).evaluate())
            (e.renderObject! as RenderBox).localToGlobal(Offset.zero) &
                (e.renderObject! as RenderBox).size,
      ];
      expect(buttons.any(lane.overlaps), isTrue);
      expect(find.byKey(petKey), findsNothing);
      for (final key in <String>['pet-header-bubble', 'go-bubble']) {
        expect(
          find.byKey(ValueKey<String>(key)).hitTestable(),
          findsNothing,
          reason: key,
        );
      }

      navigator.currentState!.pop();
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
      expect(tester.getRect(find.byKey(petKey)), lane);
      await leave(tester);
    });
  }
}
