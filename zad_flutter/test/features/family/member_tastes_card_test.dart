import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/family/data/member_tastes_remote.dart';
import 'package:zad/shared/family/presentation/member_tastes_card.dart';

class _Remote implements MemberTastesRemote {
  new(this.answer);

  final MemberTastes? answer;
  final writes = <String>[];

  @override
  Future<MemberTastes?> fetch(String? member) async => answer;

  @override
  Future<void> set(String? member, String item, {required bool liked}) async =>
      writes.add('set $member $item $liked');

  @override
  Future<void> remove(String id) async => writes.add('remove $id');
}

Future<void> _pump(WidgetTester tester, _Remote remote) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [memberTastesRemoteProvider.overrideWithValue(remote)],
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: ZadL10n.localizationsDelegates,
        supportedLocales: ZadL10n.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: MemberTastesCard(
              memberId: 'm',
              wrap: (child) => Card(child: child),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('adds through the remote and deletes', (tester) async {
    final remote = _Remote(
      const MemberTastes(
        canAdd: true,
        tastes: <MemberTaste>[
          MemberTaste(id: 't1', item: 'okra', liked: false, canDelete: true),
        ],
      ),
    );
    await _pump(tester, remote);
    expect(find.text('Not to their taste: okra'), findsOneWidget);
    await tester.tap(find.byTooltip('Delete this note'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add a favourite'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'rice');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(remote.writes, <String>['remove t1', 'set m rice true']);
  });

  testWidgets('shows nothing to a viewer who may not see them', (tester) async {
    await _pump(tester, _Remote(null));
    expect(find.byType(Card), findsNothing);
  });
}
