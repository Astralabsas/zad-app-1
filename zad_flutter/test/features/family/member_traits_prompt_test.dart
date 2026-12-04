// E33 7.1: an adult who has not answered is asked once on the family screen's
// card; approving or keeping it private puts it away for good, and the server's
// "minor / no family / decided" answers show nothing.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/family/data/member_traits_remote.dart';
import 'package:zad/shared/family/presentation/member_traits_prompt.dart';

class _Remote implements MemberTraitsRemote {
  new({this.inference = 'self', this.canShare = true, this.decided});

  final String inference;
  final bool canShare;
  final String? decided;
  final List<String> calls = <String>[];

  @override
  Future<MemberTraits> fetch(String? member) async => MemberTraits(
    isMe: true,
    inference: inference,
    canShare: canShare,
    consent: decided,
  );

  @override
  Future<void> add(String? member, String text) async {}

  @override
  Future<void> delete(String id) async {}

  @override
  Future<void> judge(String? member, String key, String verdict) async {}

  @override
  Future<void> consent(String status) async => calls.add(status);
}

void main() {
  late Directory dir;
  late ZadLocalStore store;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zad_trait_prompt');
    Hive.init(dir.path);
    store = await ZadLocalStore.open();
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  Future<void> pump(WidgetTester tester, _Remote remote) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memberTraitsRemoteProvider.overrideWithValue(remote),
          localStoreProvider.overrideWithValue(store),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: const Scaffold(body: TraitConsentPrompt(userId: 'u1')),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  final title = find.text('تحب مسؤول العيلة يشوف سماتك؟');

  for (final (name, button, sent) in <(String, String, List<String>)>[
    ('approving', 'خلّي مسؤول العيلة يشوفها', <String>['approved']),
    ('keeping private', 'خليها خاصة', <String>[]),
  ]) {
    testWidgets('$name puts it away for good', (tester) async {
      final remote = _Remote();
      await pump(tester, remote);
      expect(title, findsOneWidget);

      await tester.runAsync(() async {
        await tester.tap(find.text(button));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      expect(title, findsNothing);
      expect(remote.calls, sent);

      await pump(tester, _Remote());
      expect(title, findsNothing);
    });
  }

  testWidgets('nothing for a child, no family, or a decided adult', (
    tester,
  ) async {
    for (final remote in <_Remote>[
      _Remote(inference: 'minor'),
      _Remote(canShare: false),
      _Remote(inference: 'stopped', decided: 'stopped'),
      _Remote(decided: 'approved'),
    ]) {
      await pump(tester, remote);
      expect(title, findsNothing);
    }
  });
}
