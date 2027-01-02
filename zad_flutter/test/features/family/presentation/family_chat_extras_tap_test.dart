import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/family/presentation/family_chat_extras.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/family_chat_state.dart';

const List<FamilyMember> _members = <FamilyMember>[
  FamilyMember(id: 'm2', userId: 'u2', role: FamilyRole.member, alias: 'بسمة'),
  FamilyMember(id: 'm3', userId: 'u3', role: FamilyRole.member, alias: 'جمال'),
];

void main() {
  Future<void> pump(WidgetTester tester, MessageReceipt? receipt) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ZadTheme.light(),
        locale: const Locale('ar'),
        localizationsDelegates: ZadL10n.localizationsDelegates,
        supportedLocales: ZadL10n.supportedLocales,
        home: Scaffold(
          body: Center(
            child: ChatTicks(
              receipt: receipt,
              color: Colors.grey,
              members: _members,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('the ticks of a sent message list who read it and who got it', (
    tester,
  ) async {
    await pump(
      tester,
      MessageReceipt(
        recipients: 2,
        delivered: 2,
        read: 1,
        readers: <MessageReader>[
          MessageReader(memberId: 'm2', readAt: DateTime.utc(2026, 12)),
          const MessageReader(memberId: 'm3'),
        ],
      ),
    );
    await tester.tap(find.byKey(const ValueKey<String>('chat-ticks')));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('بسمة'), findsOneWidget);
    expect(find.text('جمال'), findsOneWidget);
  });

  testWidgets('the ticks of a message not answered yet open nothing', (
    tester,
  ) async {
    await pump(tester, null);
    await tester.tap(find.byKey(const ValueKey<String>('chat-ticks')));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
  });
}
