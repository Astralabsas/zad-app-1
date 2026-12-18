// The agent's app_command, end to end on the client: every screen the server
// lets the model name opens something here, and the response is read the way
// zad-brain writes it.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/features/chat/presentation/agent_screen_router.dart';
import 'package:zad/shared/chat/domain/agent_screen.dart';
import 'package:zad/shared/chat/domain/agent_turn.dart';
import 'package:zad/shared/navigation/pending_add_form.dart';
import 'package:zad/shared/navigation/pending_highlight.dart';
import 'package:zad/shared/navigation/zad_screens.dart';

/// `APP_COMMAND_SCREENS` as zad-brain's validators.ts declares it.
List<String> _serverScreens() {
  final src = File('../supabase/functions/zad-brain/validators.ts')
      .readAsStringSync();
  final body = RegExp(
    r'APP_COMMAND_SCREENS = \[(.*?)\] as const',
    dotAll: true,
  ).firstMatch(src)!.group(1)!;
  final withoutComments = body.replaceAll(RegExp('//[^\n]*'), '');
  return RegExp('"([a-z_]+)"')
      .allMatches(withoutComments)
      .map((m) => m.group(1)!)
      .toList();
}

void main() {
  test('every screen the server accepts opens something here', () {
    final server = _serverScreens();
    expect(server, isNotEmpty);
    for (final s in server) {
      expect(AgentScreen.fromWire(s), isNotNull, reason: s);
    }
  });

  test('and every screen here is one the server accepts', () {
    final server = _serverScreens().toSet();
    for (final s in AgentScreen.values) {
      expect(server, contains(s.wireName), reason: s.name);
    }
  });

  test('wire names are unique', () {
    final names = AgentScreen.values.map((s) => s.wireName).toList();
    expect(names.toSet(), hasLength(names.length));
  });

  group('AgentTurn.fromJson reads app_commands', () {
    test('screen, action and highlight', () {
      final turn = AgentTurn.fromJson(<String, dynamic>{
        'reply': 'تمام',
        'app_commands': <Object?>[
          <String, dynamic>{
            'screen': 'shopping',
            'action': 'add_item',
            'highlight_name': ' لبن ',
          },
          <String, dynamic>{
            'screen': 'camera_receipt',
            'action': 'open',
            'highlight_name': null,
          },
        ],
      });
      expect(turn.appCommands, hasLength(2));
      expect(turn.appCommands[0].screen, AgentScreen.shopping);
      expect(turn.appCommands[0].action, AgentScreenAction.addItem);
      expect(turn.appCommands[0].highlightName, 'لبن');
      expect(turn.appCommands[1].screen, AgentScreen.cameraReceipt);
      expect(turn.appCommands[1].highlightName, isNull);
    });

    test('an unknown screen is dropped, an unknown action is an open', () {
      final turn = AgentTurn.fromJson(<String, dynamic>{
        'reply': 'تمام',
        'app_commands': <Object?>[
          <String, dynamic>{'screen': 'moon', 'action': 'open'},
          <String, dynamic>{'screen': 'debts', 'action': 'dance'},
          'garbage',
        ],
      });
      expect(turn.appCommands, hasLength(1));
      expect(turn.appCommands.single.screen, AgentScreen.debts);
      expect(turn.appCommands.single.action, AgentScreenAction.open);
    });

    test('absent means none', () {
      final turn = AgentTurn.fromJson(<String, dynamic>{'reply': 'تمام'});
      expect(turn.appCommands, isEmpty);
    });
  });

  group('a turn that changed the household refreshes its screens', () {
    AgentTurn turn(String tool, {bool ok = true}) => AgentTurn(
      reply: 'تمام',
      executed: <AgentExecuted>[
        AgentExecuted(tool: tool, summary: 'تم', ok: ok),
      ],
    );

    test('pantry, shopping, pharmacy and subscription tools', () {
      for (final tool in <String>[
        'add_inventory_item',
        'update_inventory_qty',
        'add_shopping_item',
        'complete_shopping_item',
        'add_pharmacy_item',
        'log_pharmacy_dose',
        'add_subscription',
      ]) {
        expect(turn(tool).touchedHousehold, isTrue, reason: tool);
      }
    });

    test('not money, not a failed write', () {
      expect(turn('log_transaction').touchedHousehold, isFalse);
      expect(turn('add_inventory_item', ok: false).touchedHousehold, isFalse);
      expect(turn('remember').touchedHousehold, isFalse);
    });
  });

  group('add_item asks for the add form of', () {
    Future<String?> run(
      WidgetTester tester,
      AgentScreen screen,
      AgentScreenAction action,
    ) async {
      var opened = 0;
      ZadScreens.showFamilySavingsScreen = (_) async => opened++;
      ZadScreens.showMyPlaces = (_) async => opened++;
      ZadScreens.showAppointmentsScreen = (_) async => opened++;
      late WidgetRef ref;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Consumer(
              builder: (context, r, _) {
                ref = r;
                return TextButton(
                  onPressed: () => openAgentScreen(
                    context,
                    r,
                    AgentAppCommand(screen: screen, action: action),
                  ),
                  child: const Text('go'),
                );
              },
            ),
          ),
        ),
      );
      await tester.tap(find.text('go'));
      await tester.pump();
      expect(opened, 1);
      final asked = ref.read(pendingAddFormProvider);
      return asked;
    }

    testWidgets('add_item sets the flag the screen takes', (tester) async {
      expect(
        await run(tester, AgentScreen.savings, AgentScreenAction.addItem),
        'savings',
      );
      expect(
        await run(tester, AgentScreen.places, AgentScreenAction.addItem),
        'places',
      );
      expect(
        await run(
          tester,
          AgentScreen.appointments,
          AgentScreenAction.addItem,
        ),
        'appointments',
      );
    });

    testWidgets('open leaves the screen alone', (tester) async {
      expect(
        await run(tester, AgentScreen.savings, AgentScreenAction.open),
        isNull,
      );
    });

    testWidgets('familyChat opens showFamilyChat, not showFamilyScreen', (
      tester,
    ) async {
      var openedChat = 0;
      var openedFamily = 0;
      ZadScreens.showFamilyChat = (_) async => openedChat++;
      ZadScreens.showFamilyScreen = (_, {initialTab = 0}) async =>
          openedFamily++;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Consumer(
              builder: (context, r, _) => TextButton(
                onPressed: () => openAgentScreen(
                  context,
                  r,
                  const AgentAppCommand(
                    screen: AgentScreen.familyChat,
                    action: AgentScreenAction.open,
                  ),
                ),
                child: const Text('go'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('go'));
      await tester.pump();
      expect(openedChat, 1);
      expect(openedFamily, 0);
    });

    testWidgets('obligations opens finances on tab 1', (tester) async {
      final tabs = <int>[];
      ZadScreens.showFinancesScreen = (_, {initialTab = 0}) async =>
          tabs.add(initialTab);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Consumer(
              builder: (context, r, _) => Column(
                children: <Widget>[
                  TextButton(
                    onPressed: () => openAgentScreen(
                      context,
                      r,
                      const AgentAppCommand(
                        screen: AgentScreen.budget,
                        action: AgentScreenAction.open,
                      ),
                    ),
                    child: const Text('budget'),
                  ),
                  TextButton(
                    onPressed: () => openAgentScreen(
                      context,
                      r,
                      const AgentAppCommand(
                        screen: AgentScreen.obligations,
                        action: AgentScreenAction.open,
                      ),
                    ),
                    child: const Text('obligations'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('budget'));
      await tester.tap(find.text('obligations'));
      await tester.pump();
      expect(tabs, <int>[0, 1]);
    });

    testWidgets('assistantAlerts opens showAssistantAlertsScreen', (
      tester,
    ) async {
      var openedAlerts = 0;
      var openedSettings = 0;
      ZadScreens.showAssistantAlertsScreen = (_) async => openedAlerts++;
      ZadScreens.showSettingsScreen = (_) async => openedSettings++;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Consumer(
              builder: (context, r, _) => TextButton(
                onPressed: () => openAgentScreen(
                  context,
                  r,
                  const AgentAppCommand(
                    screen: AgentScreen.assistantAlerts,
                    action: AgentScreenAction.open,
                  ),
                ),
                child: const Text('go'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('go'));
      await tester.pump();
      expect(openedAlerts, 1);
      expect(openedSettings, 0);
    });

    testWidgets('camera opens openZadCamera', (tester) async {
      var openedCamera = 0;
      var openedPantry = 0;
      ZadScreens.openZadCamera = (_) async => openedCamera++;
      ZadScreens.showPantryPhotoSheet = (_) async => openedPantry++;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Consumer(
              builder: (context, r, _) => TextButton(
                onPressed: () => openAgentScreen(
                  context,
                  r,
                  const AgentAppCommand(
                    screen: AgentScreen.camera,
                    action: AgentScreenAction.open,
                  ),
                ),
                child: const Text('go'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('go'));
      await tester.pump();
      expect(openedCamera, 1);
      expect(openedPantry, 0);
    });
  });

  group('highlight dispatches pendingHighlightProvider (5.12)', () {
    testWidgets('stores screen and target name for highlight commands', (
      tester,
    ) async {
      var opened = 0;
      ZadScreens.showHouseholdSection = (_, _) async => opened++;
      late WidgetRef ref;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Consumer(
              builder: (context, r, _) {
                ref = r;
                return TextButton(
                  onPressed: () => openAgentScreen(
                    context,
                    r,
                    const AgentAppCommand(
                      screen: AgentScreen.inventory,
                      action: AgentScreenAction.highlight,
                      highlightName: 'لبن',
                    ),
                  ),
                  child: const Text('go'),
                );
              },
            ),
          ),
        ),
      );
      await tester.tap(find.text('go'));
      await tester.pump();
      expect(opened, 1);
      final pending = ref.read(pendingHighlightProvider);
      expect(pending, isNotNull);
      expect(pending!.screen, 'inventory');
      expect(pending.name, 'لبن');
    });

    testWidgets('ignores highlight without name and non-highlight actions', (
      tester,
    ) async {
      ZadScreens.showSubscriptionsScreen = (_) async {};
      late WidgetRef ref;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Consumer(
              builder: (context, r, _) {
                ref = r;
                return Column(
                  children: <Widget>[
                    TextButton(
                      onPressed: () => openAgentScreen(
                        context,
                        r,
                        const AgentAppCommand(
                          screen: AgentScreen.subscriptions,
                          action: AgentScreenAction.highlight,
                        ),
                      ),
                      child: const Text('empty'),
                    ),
                    TextButton(
                      onPressed: () => openAgentScreen(
                        context,
                        r,
                        const AgentAppCommand(
                          screen: AgentScreen.subscriptions,
                          action: AgentScreenAction.open,
                          highlightName: 'Netflix',
                        ),
                      ),
                      child: const Text('open'),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );
      await tester.tap(find.text('empty'));
      await tester.pump();
      expect(ref.read(pendingHighlightProvider), isNull);
      await tester.tap(find.text('open'));
      await tester.pump();
      expect(ref.read(pendingHighlightProvider), isNull);
    });
  });
}
