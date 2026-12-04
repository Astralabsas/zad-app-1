// E31-د: the «tell someone awake» opt-in is off until tapped, and is not drawn
// for an account the server does not offer it to.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/components/zad_kotlin_surfaces.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/profile/presentation/urgent_relay_switch.dart';
import 'package:zad/shared/sleep/data/urgent_relay_remote.dart';

class _Remote implements UrgentRelayRemote {
  new({required this.eligible});
  final bool eligible;
  bool on = false;
  final List<bool> calls = <bool>[];

  @override
  Future<UrgentRelaySetting> load() async => (eligible: eligible, on: on);
  @override
  Future<void> set({required bool on}) async {
    calls.add(on);
    this.on = on;
  }
}

void main() {
  Future<void> pump(WidgetTester tester, _Remote remote) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [urgentRelayRemoteProvider.overrideWithValue(remote)],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('en'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          home: const Scaffold(body: UrgentRelaySwitch()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('off until tapped', (tester) async {
    final remote = _Remote(eligible: true);
    await pump(tester, remote);
    expect(tester.widget<ZadSwitch>(find.byType(ZadSwitch)).value, isFalse);
    expect(remote.calls, isEmpty);
    await tester.tap(find.byType(ZadSwitch));
    await tester.pumpAndSettle();
    expect(remote.calls, <bool>[true]);
    expect(tester.widget<ZadSwitch>(find.byType(ZadSwitch)).value, isTrue);
  });

  testWidgets('not drawn when not offered', (tester) async {
    await pump(tester, _Remote(eligible: false));
    expect(find.byType(ZadSwitch), findsNothing);
  });
}
