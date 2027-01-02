// Zado rests in the lane the bottom bar leaves him: on no tab does he stand
// on a sum of money or on anything tappable, and no bubble of his on money.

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
              hits.addAll(on.money.map((h) => '$key $rect on $h'));
              for (final h in on.taps) {
                debugPrint('COVERS $key $rect on $h');
              }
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
}
