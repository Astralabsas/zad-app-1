// «خطة الشرا»: one tap sends the ask and opens the chat.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/shared/chat/application/chat_controller.dart';
import 'package:zad/shared/chat/domain/screen_matcher.dart';
import 'package:zad/shared/chat/presentation/shop_plan_button.dart';
import 'package:zad/shared/navigation/shell_navigation.dart';

class _Chat extends ChatController {
  final List<String> sent = <String>[];

  @override
  ChatView build() => const ChatView();

  @override
  Future<void> send(String raw, {bool viaVoice = false}) async => sent.add(raw);
}

void main() {
  testWidgets('asks for the plan and opens the chat', (tester) async {
    final chat = _Chat();
    final container = ProviderContainer(
      overrides: [chatControllerProvider.overrideWith(() => chat)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: ZadTheme.light(),
          home: const Scaffold(body: ShopPlanButton()),
        ),
      ),
    );
    expect(tester.getSize(find.byType(FilledButton)).height, greaterThan(43));
    await tester.tap(find.text('خطة الشرا: أشتري إيه ومنين'));
    expect(chat.sent, <String>['اعملي خطة شرا: أشتري إيه ومنين والأرخص فين؟']);
    expect(
      matchScreenUtterance(chat.sent.single),
      isNull,
      reason: 'the ask reaches Zad, it does not open a screen',
    );
    expect(container.read(shellNavigationProvider), ShellTab.chat);
  });
}
