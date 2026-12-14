// Row 4.6: several writes from one sentence sit under one card; each line has
// its own remove and one tap confirms the lines that are left.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/chat/presentation/chat_screen.dart';
import 'package:zad/shared/chat/application/chat_controller.dart';
import 'package:zad/shared/chat/domain/agent_turn.dart';

class _Chat extends ChatController {
  AgentProposal? confirmed;

  @override
  ChatView build() => const ChatView();

  @override
  Future<bool> confirm(String messageId, AgentProposal proposal) async {
    confirmed = proposal;
    return true;
  }
}

void main() {
  testWidgets('remove one of three lines, one tap confirms the other two', (
    tester,
  ) async {
    final chat = _Chat();
    final lines = <Map<String, dynamic>>[
      {
        'tool': 'log_transaction',
        'input': {'amount': 850},
        'summary': 'meat',
      },
      {
        'tool': 'add_shopping_item',
        'input': {'item_name': 'milk'},
        'summary': 'milk',
      },
      {
        'tool': 'add_appointment',
        'input': {'title': 'x'},
        'summary': 'visit',
      },
    ];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [chatControllerProvider.overrideWith(() => chat)],
        child: MaterialApp(
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: Scaffold(
            body: ChatBundleCard(
              messageId: 'm1',
              proposal: AgentProposal(
                tool: 'bundle',
                summary: 's',
                input: <String, dynamic>{'items': lines},
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('meat'), findsOneWidget);
    expect(find.text('milk'), findsOneWidget);
    expect(find.text('visit'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('bundle-remove-1')));
    await tester.pump();
    expect(find.text('milk'), findsNothing);

    await tester.tap(find.byKey(const ValueKey<String>('bundle-confirm')));
    await tester.pump();
    expect(chat.confirmed?.tool, 'bundle');
    final kept = (chat.confirmed!.input['items'] as List)
        .cast<Map<String, dynamic>>();
    expect(kept.map((l) => l['tool']), ['log_transaction', 'add_appointment']);
  });
}
