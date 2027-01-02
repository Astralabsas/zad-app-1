// Customer journeys: tap, type, then check what the customer ends up seeing.
// Run as widget tests (test/app/journeys_test.dart) and on the cloud emulator
// (integration_test/visual_check_test.dart). No server.
//
// The pantry, shopping list, pharmacy and transactions are the app's real
// controllers and repositories over in-memory boxes and offline remotes, so a
// journey goes through the same write the phone makes. The family and the chef
// are the screen tour's fake data (screen_tour.dart).
//
// Each journey is its own testWidgets with empty boxes. A step that cannot be
// done ends its journey; a wrong outcome is noted and the journey goes on.
// Every failure names the journey and the step, and all are reported at the
// end. Rows are found by key, tooltip or wording, never by position.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:zad/app/shell/zad_tour.dart';
import 'package:zad/app/zad_shell.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/budget/presentation/budget_available_card.dart';
import 'package:zad/features/intelligence/application/analysis_provider.dart';
import 'package:zad/features/intelligence/presentation/analysis/analysis_categories.dart';
import 'package:zad/features/intelligence/presentation/analysis/analysis_rows.dart';
import 'package:zad/features/recipes/application/chef_picks_providers.dart';
import 'package:zad/features/recipes/presentation/recipe_detail_screen.dart';
import 'package:zad/features/recipes/presentation/recipes_view.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/alerts/application/local_reminders.dart';
import 'package:zad/shared/errands/data/errand_inbox.dart';
import 'package:zad/shared/inventory/data/inventory_remote.dart';
import 'package:zad/shared/inventory/data/inventory_repository.dart';
import 'package:zad/shared/inventory/data/shopping_list_repository.dart';
import 'package:zad/shared/modes/application/modes_controller.dart';
import 'package:zad/shared/pharmacy/data/pharmacy_remote.dart';
import 'package:zad/shared/pharmacy/data/pharmacy_repository.dart';
import 'package:zad/shared/sync/live_sync.dart';
import 'package:zad/shared/transactions/domain/transaction.dart';
import 'package:zad/shared/worlds/world_tabs.dart';

import 'analysis_answer.dart';
import 'quiet_household.dart';
import 'screen_tour.dart';
import 'shell_harness.dart';

/// Saves a picture of the screen under an ASCII name.
typedef JourneyCapture = Future<void> Function(String name);

// Remotes with no server: every call refuses at once, so a write stays in the
// cache and the queue, as on a phone with no network.
Future<Never> _offline() =>
    Future<Never>.error(const SocketException('offline'));

class _NoPantryServer implements InventoryRemote {
  @override
  dynamic noSuchMethod(Invocation invocation) => _offline();
}

class _NoShoppingServer implements ShoppingListRemote {
  @override
  dynamic noSuchMethod(Invocation invocation) => _offline();
}

class _NoPharmacyServer implements PharmacyRemote {
  @override
  dynamic noSuchMethod(Invocation invocation) => _offline();
}

/// The boxes the journeys add to the harness's: it shares one box between the
/// pantry, the list, the pharmacy and the chat.
class _Boxes {
  late Box<String> pantry;
  late Box<String> shopping;
  late Box<String> pharmacy;

  Future<Box<String>> _open(String name) =>
      Hive.openBox<String>(name, bytes: Uint8List(0));

  /// Every box empty, then what the harness starts with.
  Future<void> reset(ShellHarness harness) async {
    await harness.open();
    pantry = await _open('journey_pantry');
    shopping = await _open('journey_shopping');
    pharmacy = await _open('journey_pharmacy');
    for (final box in <Box<String>>[
      harness.documents,
      harness.deviceBox,
      harness.transactions,
      harness.outboxBox,
      harness.subsBox,
      harness.chatBox,
      pantry,
      shopping,
      pharmacy,
    ]) {
      await box.clear();
    }
    await harness.open();
  }
}

class _Stop implements Exception;

class _Journey {
  new(this.name, this.tester, this.capture);

  final String name;
  final WidgetTester tester;
  final JourneyCapture capture;
  final List<String> failures = <String>[];

  String _step = 'start';
  int _number = 0;
  int _items = 0;

  void fail(Object what) {
    final line = '$name, step $_number «$_step»: $what';
    if (!failures.contains(line)) failures.add(line);
  }

  Future<void> settle([int frames = 10]) async {
    // Never pumpAndSettle: the scenes loop for ever.
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
  }

  /// One thing the customer does or looks at, then a picture.
  Future<void> step(String title, Future<void> Function() action) async {
    _number++;
    _step = title;
    Object? broke;
    try {
      await action();
      await settle();
    } on Object catch (e) {
      broke = e;
    }
    final slug = title.replaceAll(RegExp('[^A-Za-z0-9]+'), '-');
    await capture(
      'j_${name}_${_number.toString().padLeft(2, '0')}_$slug'
      '${broke == null ? '' : '_FAILED'}',
    );
    if (broke != null) {
      fail('$broke'.split('\n').first);
      throw _Stop();
    }
  }

  /// A wrong outcome: noted, and the journey goes on.
  void check(String expected, {required bool ok}) {
    if (!ok) fail('expected $expected');
  }

  /// Scrolls the page on top until [finder] is built and in view.
  Future<void> reveal(Finder finder, String what) async {
    for (var turn = 0; turn < 20; turn++) {
      if (finder.evaluate().isNotEmpty) {
        // Mid-page: the living home's header and the bar float over its edges.
        await Scrollable.ensureVisible(finder.evaluate().first, alignment: 0.5);
        await settle(3);
        return;
      }
      var moved = false;
      for (final element in find.byType(Scrollable).evaluate()) {
        if (!(ModalRoute.of(element)?.isCurrent ?? true)) continue;
        final p =
            ((element as StatefulElement).state as ScrollableState).position;
        if (p.axis != Axis.vertical || !p.hasContentDimensions) continue;
        if (p.maxScrollExtent <= p.pixels + 1) continue;
        p.jumpTo(
          (p.pixels + p.viewportDimension * 0.5).clamp(0.0, p.maxScrollExtent),
        );
        moved = true;
      }
      await settle(2);
      if (!moved && finder.evaluate().isEmpty) break;
    }
    throw TestFailure('not on screen: $what');
  }

  Future<void> tap(Finder finder, String what) async {
    await reveal(finder, what);
    final reachable = finder.hitTestable();
    if (reachable.evaluate().isEmpty) {
      throw TestFailure('covered, cannot be tapped: $what');
    }
    await tester.tap(reachable.first);
    await settle();
  }

  Future<void> type(Finder field, String text, String what) async {
    await reveal(field, what);
    await tester.enterText(field.first, text);
    await settle(2);
  }

  /// Closes a first-run sheet or tour card if one is open.
  Future<void> dismissOverlays() async {
    for (var i = 0; i < 4; i++) {
      await settle(3);
      final close = <Finder>[
        find.text('مش دلوقتي'),
        find.text('تخطي'),
        find.text('تمام'),
      ].where((f) => f.hitTestable().evaluate().isNotEmpty);
      if (close.isEmpty) return;
      await tester.tap(close.first.hitTestable().first);
    }
  }

  Finder field(String labelOrHint) =>
      find.widgetWithText(TextField, labelOrHint);

  /// [text] inside [of], as a whole line.
  bool shows(Finder of, String text) => find
      .descendant(
        of: of,
        matching: find.textContaining(text, findRichText: true),
      )
      .evaluate()
      .isNotEmpty;

  /// [text] as a label on screen — not as what is still typed in a field.
  Finder label(String text) =>
      find.byWidgetPredicate((w) => w is Text && w.data == text);

  /// A new row id for the repositories.
  String newId() => 'journey-${_items++}';
}

List<Override> _household(_Journey j, _Boxes boxes, ShellHarness harness) =>
    <Override>[
      // The quiet household, less the pantry, list and pharmacy.
      modesControllerProvider.overrideWith(QuietModes.new),
      supabaseClientProvider.overrideWithValue(quietSupabase),
      localRemindersProvider.overrideWith(QuietReminders.new),
      liveSyncProvider.overrideWith(
        (ref) => LiveSync(changes: QuietLiveChanges(), onChange: (_) async {}),
      ),
      ...quietOrbOverrides,
      adsAllowedProvider.overrideWithValue(false),
      inventoryRepositoryProvider.overrideWith(
        (ref) => InventoryRepository(
          cache: boxes.pantry,
          remote: _NoPantryServer(),
          outbox: () => ref.read(outboxProvider),
          newId: j.newId,
          signedInUserId: () => 'user-1',
          clock: () => harness.now,
        ),
      ),
      shoppingListRepositoryProvider.overrideWith(
        (ref) => ShoppingListRepository(
          cache: boxes.shopping,
          remote: _NoShoppingServer(),
          outbox: () => ref.read(outboxProvider),
          newId: j.newId,
          signedInUserId: () => 'user-1',
        ),
      ),
      pharmacyRepositoryProvider.overrideWith(
        (ref) => PharmacyRepository(
          cache: boxes.pharmacy,
          remote: _NoPharmacyServer(),
          outbox: () => ref.read(outboxProvider),
          newId: j.newId,
          signedInUserId: () => 'user-1',
        ),
      ),
    ];

/// A signed-in app with a family of two, on its home tab.
Future<void> _openApp(_Journey j, ProviderContainer container) async {
  await j.tester.pumpWidget(tourApp(container, const ZadShell()));
  await j.settle();
  await j.dismissOverlays();
}

// ── 1. an expense moves the money ─────────────────────────────────────────

Future<void> _expense(_Journey j, ProviderContainer container) async {
  final l = zadL10nArabic;
  final card = find.byKey(const ValueKey<String>('figure-money'));
  bool figure(String amount) =>
      j.shows(card, amount) || j.shows(card, '≈ $amount');

  await j.step('open home', () async {
    await _openApp(j, container);
    // The living home puts the house map first, so the figure is lower down.
    await j.reveal(card, 'the money figure');
    j.check('the money figure to read 1,000', ok: figure('1,000'));
    // Back to the top, where the quick expense button is.
    await j.tester.drag(find.byType(Scrollable).first, const Offset(0, 3000));
    await j.settle(3);
  });
  await j.step('open quick expense', () async {
    await j.tap(
      find.byKey(const ValueKey<String>('page-add')),
      'the quick expense button',
    );
  });
  await j.step('type the expense', () async {
    await j.type(j.field(l.quickNameHint), 'قهوة', 'the name field');
    await j.type(j.field('0.00'), '150', 'the amount field');
  });
  await j.step('send', () async {
    await j.tap(find.text(l.commonSend), 'send');
    j.check('the sheet to close', ok: j.field('0.00').evaluate().isEmpty);
  });
  await j.step('home figure moved', () async {
    await j.reveal(card, 'the money figure');
    j
      ..check('the money figure to read 850 after 150', ok: figure('850'))
      ..check('the old figure 1,000 to be gone', ok: !figure('1,000'));
  });
  await j.step('money tab agrees', () async {
    await j.tap(find.byKey(ZadTourKeys.menu), 'the money tab');
    await j.dismissOverlays();
    final available = find.byType(BudgetAvailableCard);
    await j.reveal(available, 'the available card');
    j.check(
      'معاك to read 850',
      ok: j.shows(available, '≈ 850') || j.shows(available, '850'),
    );
    j.check(
      'no «${l.coverageBlind}» beside a recorded expense',
      ok: find.text(l.coverageBlind).evaluate().isEmpty,
    );
  });
}

// ── 2. a medicine typed by hand ───────────────────────────────────────────

// Holds once PR #953 (no invented medicine schedules) is merged. Before it,
// the form fills an empty schedule with 09:00 and this journey fails.
Future<void> _medicine(_Journey j, ProviderContainer container) async {
  final l = zadL10nArabic;
  const name = 'بانادول';

  await j.step('open the house tab', () async {
    await _openApp(j, container);
    await j.tap(find.byKey(ZadTourKeys.house), 'the house tab');
    await j.dismissOverlays();
  });
  await j.step('open the pharmacy', () async {
    await j.tap(
      find.widgetWithText(ZadWorldTab, l.worldLabelPh),
      'the pharmacy chip',
    );
    await j.dismissOverlays();
  });
  await j.step('open add medicine', () async {
    await j.tap(find.byTooltip(l.phAdd), 'the add medicine button');
  });
  // The quantity starts empty: nothing is invented for the customer.
  await j.step('type the name and the quantity', () async {
    await j.type(j.field(l.phFieldName), name, 'the medicine name field');
    await j.type(j.field(l.phFieldQty), '20', 'the quantity field');
  });
  await j.step('save', () async {
    await j.tap(find.widgetWithText(FilledButton, l.phSave), 'save');
    j.check('the form to close', ok: j.field(l.phFieldName).evaluate().isEmpty);
  });
  await j.step('the medicine is listed', () async {
    await j.reveal(j.label(name), 'the new medicine');
  });
  await j.step('no invented dose times', () async {
    final saved = container
        .read(pharmacyRepositoryProvider)
        .cached()
        .where((m) => m.name == name)
        .toList();
    j.check('one saved medicine, got ${saved.length}', ok: saved.length == 1);
    final times = <String>[
      for (final m in saved)
        for (final t in m.doseTimes) t.wireName,
    ];
    j.check('no dose times, got $times', ok: times.isEmpty);
    final clock = find.textContaining(RegExp(r'\b\d{1,2}:\d{2}\b'));
    j.check(
      'no clock time on the page, got '
      '${clock.evaluate().map((e) => (e.widget as Text).data).toList()}',
      ok: clock.evaluate().isEmpty,
    );
  });
}

// ── 3. pantry and shopping list ───────────────────────────────────────────

Future<void> _pantryAndList(_Journey j, ProviderContainer container) async {
  final l = zadL10nArabic;
  const food = 'زيتون';
  const wanted = 'سكر';

  await j.step('open the pantry', () async {
    await _openApp(j, container);
    await j.tap(find.byKey(ZadTourKeys.house), 'the house tab');
    await j.dismissOverlays();
  });
  await j.step('open add pantry item', () async {
    await j.tap(find.byTooltip(l.pantryAddManual), 'the pantry add button');
  });
  await j.step('type and save the pantry item', () async {
    await j.type(j.field(l.pantryNameHint), food, 'the pantry name field');
    await j.tap(find.text(l.commonSave), 'save');
    j.check(
      'the dialog to close',
      ok: j.field(l.pantryNameHint).evaluate().isEmpty,
    );
  });
  await j.step('the pantry item is listed', () async {
    await j.reveal(j.label(food), 'the new pantry item');
  });
  await j.step('open the shopping list', () async {
    await j.tap(
      find.widgetWithText(ZadWorldTab, l.worldLabelShop),
      'the shopping chip',
    );
    await j.dismissOverlays();
  });
  await j.step('add to the list', () async {
    await j.type(j.field(l.shopAddHint), wanted, 'the list entry field');
    await j.tap(find.byTooltip(l.shopAddTooltip), 'the add button');
  });
  await j.step('the shopping line is listed', () async {
    await j.reveal(j.label(wanted), 'the new shopping line');
  });
}

// ── 4. the chef and a recipe ──────────────────────────────────────────────

Future<void> _chef(_Journey j, ProviderContainer container) async {
  final l = zadL10nArabic;

  await j.step('open the house tab', () async {
    await _openApp(j, container);
    await j.tap(find.byKey(ZadTourKeys.house), 'the house tab');
    await j.dismissOverlays();
  });
  await j.step('open the chef', () async {
    await j.tap(
      find.widgetWithText(ZadWorldTab, l.worldLabelChef),
      'the chef chip',
    );
    await j.dismissOverlays();
    j
      ..check(
        'the chef page',
        ok: find.byType(RecipesView).evaluate().isNotEmpty,
      )
      ..check(
        'a stocked kitchen, as its «من مخزونك» cards say',
        ok: find.text(l.chefStateEmpty).evaluate().isEmpty,
      );
  });
  await j.step('open a recipe', () async {
    await j.tap(
      find.byKey(const ValueKey<String>('recipe-card-شكشوكة')),
      'the shakshuka card',
    );
    j.check(
      'the full recipe page, not a sheet or a dialog',
      ok:
          find.byType(RecipeDetailPage).evaluate().isNotEmpty &&
          find.byType(BottomSheet).evaluate().isEmpty &&
          find.byType(Dialog).evaluate().isEmpty,
    );
  });
  await j.step('the recipe steps are there', () async {
    for (final line in <String>['قطّع الطماطم', 'ضيف البيض']) {
      await j.reveal(
        find.descendant(
          of: find.byType(RecipeDetailPage),
          matching: find.textContaining(line),
        ),
        'the step «$line»',
      );
    }
  });
}

// ── 5. the family's and the brain's numbers ───────────────────────────────

Future<void> _family(_Journey j, ProviderContainer container) async {
  final l = zadL10nArabic;
  Finder place(String key) => find.byKey(ValueKey<String>('place-$key'));
  Finder member(String id) => find.byKey(ValueKey<String>('member-$id'));
  await j.step('open the family tab', () async {
    await _openApp(j, container);
    await j.tap(find.byKey(ZadTourKeys.family), 'the family tab');
    await j.dismissOverlays();
  });
  await j.step('family header and places', () async {
    j.check(
      'the header to say «${l.familyMembersCount(2)}»',
      ok: find.textContaining(l.familyMembersCount(2)).evaluate().isNotEmpty,
    );
    await j.reveal(
      find.text(l.familyWorldChores(2)),
      'the two open chores the family is told about',
    );
    // The admin's list holds the kids and goals rows, once each.
    await j.reveal(place('kids'), 'the kids row');
    await j.reveal(place('goals'), 'the goals row');
  });
  await j.step('open members', () async {
    await j.tap(place('members'), 'the members row');
  });
  Future<void> roster(String id, List<String> lines) async {
    await j.reveal(member(id), 'member $id');
    for (final line in lines) {
      j.check('member $id to show «$line»', ok: j.shows(member(id), line));
    }
  }

  await j.step('open tasks and missed doses', () async {
    // One chore open each (as «مهمتين قدامكم» counts); the rest are with Zad.
    await roster('m1', <String>[l.wsMemberTasks(1), l.profileTasksWithZad(2)]);
    await roster('m2', <String>[
      l.wsMemberTasks(1),
      l.profileTasksWithZad(1),
      l.wsMemberMissed(1),
    ]);
  });
  for (final (id, percent, tasks, trees) in <(String, int, String, String)>[
    ('m1', 72, '3/4', '2'),
    ('m2', 58, '1/2', '1'),
  ]) {
    await j.step('profile of $id', () async {
      await j.tap(member(id), 'member $id');
      for (final (key, expected) in <(String, String)>[
        ('profile-score', l.profilePercent('$percent')),
        ('profile-tasks', tasks),
        ('profile-trees', trees),
      ]) {
        final value = find.byKey(ValueKey<String>(key));
        await j.reveal(value, key);
        final got = j.tester.widget<Text>(value).data;
        j.check('$key of $id to be $expected, got $got', ok: got == expected);
      }
      // 3/4 and 1/2 in the header: one still to come, as the list says.
      await j.reveal(
        find.text(l.profileUpcomingTitle('1')),
        'the upcoming title counting the one open chore',
      );
      j.tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    });
  }
}

// ── request: «محتاجين لبن» from ask to done and to an alternative ──────────

/// The inbox and its moves in memory: what the server would answer, with no
/// network. An alternative flips the row to the requester's side, as if the
/// phone changed hands.
class _FakeErrands extends Notifier<List<Errand>> implements ErrandActions {
  @override
  List<Errand> build() => const <Errand>[
    Errand(
      id: 'milk',
      status: 'pending',
      role: 'received',
      text: 'هات لبن',
      fromAlias: 'ماما',
    ),
    Errand(
      id: 'bread',
      status: 'accepted',
      role: 'received',
      text: 'هات عيش',
      fromAlias: 'ماما',
    ),
  ];

  void _set(String id, Errand Function(Errand) f) => state = <Errand>[
    for (final e in state)
      if (e.id == id) f(e) else e,
  ];

  Errand _with(Errand e, {String? status, String? role, String? altItem}) =>
      Errand(
        id: e.id,
        status: status ?? e.status,
        role: role ?? e.role,
        text: e.text,
        item: e.item,
        qty: e.qty,
        altItem: altItem ?? e.altItem,
        fromAlias: e.fromAlias,
        toAlias: e.fromAlias,
      );

  @override
  Future<String?> answer(String id, {required bool accept}) async {
    _set(id, (e) => _with(e, status: accept ? 'accepted' : 'declined'));
    return null;
  }

  @override
  Future<String?> done(
    String id, {
    required bool fromHouse,
    required num amount,
    required String item,
    num? qty,
  }) async {
    _set(id, (e) => _with(e, status: 'done'));
    return null;
  }

  @override
  Future<String?> unavailable(String id, {String? alt}) async {
    _set(
      id,
      (e) => _with(e, status: 'alt_proposed', role: 'sent', altItem: alt),
    );
    return null;
  }

  @override
  Future<String?> altAnswer(String id, {required bool ok}) async {
    _set(id, (e) => _with(e, status: ok ? 'alt_accepted' : 'declined'));
    return null;
  }

  @override
  Future<String?> approve(String id, {required bool ok}) async => null;
}

final _fakeErrands = NotifierProvider<_FakeErrands, List<Errand>>(
  _FakeErrands.new,
);

final List<Override> _requestOverrides = <Override>[
  errandInboxProvider.overrideWith((ref) {
    final list = ref.watch(_fakeErrands);
    return Future<List<Errand>>.value(list);
  }),
  errandActionsProvider.overrideWith((ref) => ref.read(_fakeErrands.notifier)),
];

Future<void> _request(_Journey j, ProviderContainer container) async {
  final l = zadL10nArabic;
  void sees(String what, Finder f) =>
      j.check('«$what» on screen', ok: f.evaluate().isNotEmpty);

  await j.step('the runner sees «هات لبن» waiting', () async {
    await _openApp(j, container);
    await j.reveal(find.text('هات لبن'), 'the milk request');
    sees(l.errandAccept, find.text(l.errandAccept));
    sees(l.errandDecline, find.text(l.errandDecline));
  });
  await j.step('accept it', () async {
    await j.tap(find.byKey(const ValueKey<String>('request-accept')), 'accept');
    await j.reveal(find.text(l.errandStAccepted), 'the accepted state');
    j.check(
      'the waiting line to be gone',
      ok: find.text(l.errandStWaiting).evaluate().isEmpty,
    );
  });
  await j.step('«جبته» with 30', () async {
    await j.tap(
      find.byKey(const ValueKey<String>('errand-bought')).first,
      'جبته',
    );
    await j.type(
      find.byKey(const ValueKey<String>('errand-amount')),
      '30',
      'the amount',
    );
    await j.tap(find.byKey(const ValueKey<String>('errand-own')), 'من جيبي');
    await j.reveal(find.text(l.errandStDone), 'the done line');
  });
  await j.step('«مش لاقيه» with an alternative', () async {
    await j.tap(
      find.byKey(const ValueKey<String>('errand-unavailable')).first,
      'مش لاقيه',
    );
    await j.type(
      find.byKey(const ValueKey<String>('errand-alt')),
      'زبادي',
      'the alternative',
    );
    await j.tap(
      find.byKey(const ValueKey<String>('errand-unavailable-send')),
      'تأكيد',
    );
  });
  await j.step('the requester sees «لقى بدله» with both answers', () async {
    await j.reveal(find.text(l.errandAltAsk('زبادي')), 'the alternative card');
    sees(l.errandAltYes, find.text(l.errandAltYes));
    sees(l.errandAltNo, find.text(l.errandAltNo));
  });
  await j.step('the requester says ماشي', () async {
    await j.tap(find.text(l.errandAltYes), 'ماشي');
    await j.reveal(
      find.text(l.errandStAltAccepted),
      'the accepted alternative',
    );
  });
}

/// Three expenses this cycle, 250 together.
/// (days ago, title, amount), all uncategorised.
const List<(int, String, double)> _seeded = <(int, String, double)>[
  (1, 'غدا', 120),
  (2, 'مواصلات', 80),
  (3, 'عيش', 50),
];

Future<void> _seedExpenses(ShellHarness harness) async {
  var i = 0;
  for (final (_, title, amount) in _seeded) {
    final txn = ZadTransaction.expense(
      id: 'seed-${i++}',
      userId: 'user-1',
      amount: amount,
      title: title,
      createdAt: harness.now.subtract(Duration(days: i)),
      wallet: Wallet.card,
      category: 'أخرى',
    );
    await harness.transactions.put(txn.id, jsonEncode(txn.toCacheJson()));
  }
}

List<Override> _brainOverrides(ShellHarness harness) => <Override>[
  analysisProvider.overrideWith(
    (ref, days) async => analysisAnswer(harness.now, _seeded),
  ),
];

Future<void> _brain(_Journey j, ProviderContainer container) async {
  final l = zadL10nArabic;
  await j.step('open the drawer', () async {
    await _openApp(j, container);
    await j.tap(find.byKey(ZadTourKeys.more), 'the drawer button');
  });
  await j.step('open the brain', () async {
    await j.tap(find.text(l.drawerBrain), 'the brain entry');
    await j.dismissOverlays();
  });
  await j.step('open the analysis from the brain', () async {
    final card = find.text(l.brainCardAnalysisTitle);
    await j.reveal(card, 'the analysis card');
    await j.tap(card, 'the analysis card');
  });
  await j.step('the analysis totals the expenses', () async {
    final hero = find.byType(AnalysisHero);
    await j.reveal(hero, 'the hero card');
    j
      ..check('the hero to read «250»', ok: j.shows(hero, '250'))
      ..check(
        'no «${l.anNoExpenseYet}» beside recorded expenses',
        ok: find.text(l.anNoExpenseYet).evaluate().isEmpty,
      );
  });
  await j.step('the categories total the expenses', () async {
    final card = find.byType(AnalysisCategories);
    await j.reveal(card, 'the categories card');
    j.check(
      'the categories to read «${l.oblKindOther} 250»',
      ok: j.shows(card, l.oblKindOther) && j.shows(card, '250'),
    );
  });
}

/// Declares one testWidgets per journey. [prepare] sizes the view (widget
/// tests; the emulator has its own). Empties the harness's boxes before each.
void defineJourneys(
  ShellHarness harness,
  JourneyCapture Function(WidgetTester tester) captureWith, {
  void Function(WidgetTester tester)? prepare,
}) {
  final boxes = _Boxes();

  void journey(
    String name,
    Future<void> Function(_Journey, ProviderContainer) walk, {
    Future<void> Function(ShellHarness)? seed,
    bool chef = false,
    List<Override> overrides = const <Override>[],
  }) {
    testWidgets('journey: $name', (tester) async {
      prepare?.call(tester);
      // Real async: a box opened or cleared under the fake clock never
      // answers.
      await tester.runAsync(() async {
        await boxes.reset(harness);
        await seed?.call(harness);
      });
      // The real keyboard is kept out of the pictures.
      tester.testTextInput.register();
      final j = _Journey(name, tester, captureWith(tester));
      final root = harness.container(
        'user-1',
        household: _household(j, boxes, harness),
        extra: [tourRosterOverride(harness)],
      );
      final container = ProviderContainer(
        parent: root,
        overrides: [
          ...tourFamilyOverrides,
          ...overrides,
          if (chef) ...<Override>[
            tourChefOverride(harness),
            // The kitchen that answer was asked about.
            tourKitchenOverride,
            chefPicksProvider.overrideWithValue(const []),
          ],
        ],
      );
      final previous = FlutterError.onError;
      FlutterError.onError = (details) {
        final first = details.exceptionAsString().split('\n').first;
        // The whole report, so a device-only failure names its widget.
        for (final line in details.toString().split('\n').take(40)) {
          debugPrintSynchronously('ZADJOURNEY-ERR|$name|$line');
        }
        final where = RegExp(r'lib/[\w/]+\.dart:\d+')
            .firstMatch(details.toString())
            ?.group(0);
        j.fail(where == null ? first : '$first [$where]');
      };
      try {
        await walk(j, container);
      } on _Stop {
        // Already noted.
      } on Object catch (e) {
        j.fail('$e'.split('\n').first);
      } finally {
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 10));
        FlutterError.onError = previous;
        container.dispose();
        root.dispose();
      }
      debugPrintSynchronously(
        'ZADJOURNEY|$name|${j.failures.isEmpty ? 'PASS' : 'FAIL'}',
      );
      for (final line in j.failures) {
        debugPrintSynchronously('ZADJOURNEY|$line');
      }
      expect(j.failures, isEmpty, reason: j.failures.join('\n'));
    }, timeout: const Timeout(Duration(minutes: 4)));
  }

  // A group, so the teardown runs when the journeys end and not when the whole
  // file does: whatever runs after (the screen tour) starts from the harness's
  // empty account, not from what the last journey wrote.
  group('journeys', () {
    tearDownAll(() => boxes.reset(harness));

    journey('expense', _expense);
    journey('medicine', _medicine);
    journey('pantry_and_list', _pantryAndList);
    journey('chef', _chef, chef: true);
    journey('family', _family);
    journey(
      'brain',
      _brain,
      seed: _seedExpenses,
      overrides: _brainOverrides(harness),
    );
    journey('request', _request, overrides: _requestOverrides);
  });
}
