// The morning digest card (E8.2): shown for today's or yesterday's digest to
// any member in the tasks tab; no row, an old row or a failed read leave no
// card and no space.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/morning_digest_card.dart';
import 'package:zad/shared/family/application/morning_digest_provider.dart';
import 'package:zad/shared/family/data/morning_digest_remote.dart';
import 'package:zad/shared/family/domain/morning_digest.dart';

class _Remote implements MorningDigestRemote {
  const new(this.row, {this.fails = false});

  final MorningDigest? row;
  final bool fails;

  @override
  Future<MorningDigest?> fetchLatest() async {
    if (fails) throw Exception('read failed');
    return row;
  }
}

const String _body = '• مهمة عليك: الغسيل';
final Finder _card = find.byKey(const ValueKey<String>('morning-digest-card'));

Future<void> _pump(
  WidgetTester tester,
  MorningDigestRemote remote, {
  Locale locale = const Locale('ar'),
}) async {
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        morningDigestRemoteProvider.overrideWithValue(remote),
        nowProvider.overrideWithValue(() => DateTime.utc(2026, 11, 29, 9)),
      ],
      child: MaterialApp(
        locale: locale,
        supportedLocales: ZadL10n.supportedLocales,
        localizationsDelegates: ZadL10n.localizationsDelegates,
        home: const Scaffold(
          body: Column(children: <Widget>[MorningDigestCard()]),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  testWidgets("today's digest shows its text", (tester) async {
    await _pump(
      tester,
      const _Remote(MorningDigest(date: '2026-11-29', body: _body)),
    );
    expect(_card, findsOneWidget);
    expect(find.text('موجز الصبح'), findsOneWidget);
    expect(find.text('النهارده'), findsOneWidget);
    expect(find.text(_body), findsOneWidget);
  });

  testWidgets("yesterday's digest shows, in ar_SA and en", (tester) async {
    const remote = _Remote(MorningDigest(date: '2026-11-28', body: _body));
    await _pump(tester, remote, locale: const Locale('ar', 'SA'));
    expect(find.text('موجز الصباح'), findsOneWidget);
    expect(find.text('أمس'), findsOneWidget);
    await _pump(tester, remote, locale: const Locale('en'));
    await tester.pumpAndSettle();
    expect(find.text('Morning digest'), findsOneWidget);
    expect(find.text('Yesterday'), findsOneWidget);
  });

  testWidgets('no row: no card and no space', (tester) async {
    await _pump(tester, const _Remote(null));
    expect(_card, findsNothing);
    expect(tester.getSize(find.byType(MorningDigestCard)).height, 0);
  });

  testWidgets('an older digest is not shown', (tester) async {
    await _pump(
      tester,
      const _Remote(MorningDigest(date: '2026-11-27', body: _body)),
    );
    expect(_card, findsNothing);
    expect(find.text(_body), findsNothing);
  });

  testWidgets('a failed read: no card, no error', (tester) async {
    await _pump(tester, const _Remote(null, fails: true));
    expect(_card, findsNothing);
    expect(tester.getSize(find.byType(MorningDigestCard)).height, 0);
    expect(tester.takeException(), isNull);
  });
}
