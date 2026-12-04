// E29: an SOS carries an explicit confirm button for another adult — not for
// the sender, not for a child — and shows who confirmed.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/family_chat_tab.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/family_life.dart';

import '../../support/quiet_household.dart';

final DateTime _now = DateTime.utc(2026, 12, 3, 12);

class _Family extends FamilyController {
  new(this.family);
  final Family family;
  @override
  FamilyView build() => FamilyView(status: InFamily(family), userId: 'um1');
  @override
  Future<void> refresh() async {}
}

class _Life extends FamilyLifeController {
  new(this.view);
  final FamilyLifeView view;
  final List<String> acked = <String>[];

  @override
  FamilyLifeView build() => view;

  @override
  Future<void> refresh() async {}

  @override
  void setChatVisible({required bool visible}) {}

  @override
  Future<void> ackSos(FamilyMessage sos) async => acked.add(sos.id);
}

FamilyMember _member(String id, FamilyRole role) =>
    FamilyMember(id: id, userId: 'u$id', role: role, alias: id);

void main() {
  late _Life life;

  Future<void> pump(
    WidgetTester tester, {
    FamilyRole role = FamilyRole.member,
    String sender = 'm2',
    Duration age = const Duration(minutes: 5),
    Map<String, String> acks = const <String, String>{},
  }) async {
    final me = _member('m1', role);
    final family = Family(
      id: 'f1',
      inviteCode: 'ZAD-1A2B3C4D5E',
      members: <FamilyMember>[me, _member('m2', FamilyRole.admin)],
    );
    life = _Life(
      FamilyLifeView(
        isLoading: false,
        sosAcks: acks,
        messages: <FamilyMessage>[
          FamilyMessage(
            id: 's1',
            senderId: sender,
            message: 'طوارئ',
            type: FamilyMessageType.sos,
            createdAt: _now.subtract(age),
          ),
        ],
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...quietOrbOverrides,
          familyControllerProvider.overrideWith(() => _Family(family)),
          familyLifeControllerProvider.overrideWith(() => life),
          supabaseClientProvider.overrideWithValue(quietSupabase),
          nowProvider.overrideWithValue(() => _now),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: Scaffold(
            body: FamilyChatTab(family: family, me: me),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  final button = find.text('أنا شفت النداء وهتابع');

  testWidgets('another adult confirms with the button', (tester) async {
    await pump(tester);
    await tester.tap(button);
    expect(life.acked, <String>['s1']);
  });

  testWidgets('no button for the sender, a child, or an old call', (
    tester,
  ) async {
    await pump(tester, sender: 'm1');
    expect(button, findsNothing);
    await tester.pumpWidget(const SizedBox());
    await pump(tester, role: FamilyRole.child);
    expect(button, findsNothing);
    await tester.pumpWidget(const SizedBox());
    await pump(tester, age: const Duration(hours: 3));
    expect(button, findsNothing);
  });

  testWidgets('a confirmed call says who, without the button', (tester) async {
    await pump(tester, acks: const <String, String>{'s1': 'um2'});
    expect(button, findsNothing);
    expect(find.text('m2 أكد إنه شاف النداء'), findsOneWidget);
  });
}
