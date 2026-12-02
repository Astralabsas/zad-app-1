// E26a: «what describes your home» on the introduction — optional, saved
// through the one door as `trait.set` / `trait.end`, and only what changed.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/app_language.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/onboarding/application/first_steps_controller.dart';
import 'package:zad/features/onboarding/presentation/introduce_yourself_screen.dart';
import 'package:zad/shared/brain/application/memory_controller.dart';
import 'package:zad/shared/brain/data/household_traits.dart';
import 'package:zad/shared/brain/data/memory_repository.dart';
import 'package:zad/shared/brain/domain/customer_profile.dart';
import 'package:zad/shared/profile/application/profile_controller.dart';

import '../../support/fonts.dart';

class _Memory extends MemoryController {
  CustomerProfile? saved;

  @override
  MemoryView build() => const MemoryView(
    snapshot: MemorySnapshot(
      profile: CustomerProfile(
        preferredName: 'أمير',
        gender: 'male',
        householdRole: 'son',
        caresFor: <String>[],
        householdSize: 2,
      ),
    ),
    hasFetched: true,
  );

  @override
  Future<MemoryWriteFailure?> saveProfile(CustomerProfile profile) async {
    saved = profile;
    return null;
  }
}

class _Steps extends FirstStepsController {
  @override
  bool build() => false;

  @override
  void arm() {}
}

class _Profile extends ProfileController {
  @override
  ProfileView build() => const ProfileView(name: 'أمير');
}

class _Traits implements HouseholdTraitsRepository {
  new([this.opened = const <String>{}]);

  final Set<String> opened;
  final List<Map<String, bool>> saves = <Map<String, bool>>[];

  @override
  Future<Set<String>> open() async => opened;

  @override
  Future<void> save(Map<String, bool> changes) async => saves.add(changes);
}

void main() {
  setUpAll(loadZadFonts);

  Future<_Memory> pump(WidgetTester tester, _Traits traits) async {
    final memory = _Memory();
    tester.view
      ..physicalSize = const Size(360, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memoryControllerProvider.overrideWith(() => memory),
          profileControllerProvider.overrideWith(_Profile.new),
          firstStepsControllerProvider.overrideWith(_Steps.new),
          householdTraitsRepositoryProvider.overrideWithValue(traits),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: kZadLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
          home: const IntroduceYourselfScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return memory;
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.scrollUntilVisible(
      find.text(text),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await tester.pump();
  }

  bool selected(WidgetTester tester, String text) =>
      tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, text)).selected;

  testWidgets('skipped: nothing is written', (tester) async {
    final traits = _Traits();
    final memory = await pump(tester, traits);
    await tap(tester, 'يلا بينا');
    expect(memory.saved, isNotNull);
    expect(traits.saves, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('several can be chosen, an open one can be closed', (
    tester,
  ) async {
    final traits = _Traits(<String>{'alone', 'newlywed'});
    await pump(tester, traits);
    await tap(tester, 'بربي ولادي لوحدي');
    expect(selected(tester, 'بربي ولادي لوحدي'), isTrue);
    await tap(tester, 'بدرس بعيد عن بلدي');
    await tap(tester, 'في البيت لوحدي');
    expect(selected(tester, 'في البيت لوحدي'), isFalse);
    // Tapped twice: back as it was, so not written.
    await tap(tester, 'عرسان جداد');
    await tap(tester, 'عرسان جداد');
    await tap(tester, 'يلا بينا');
    await tester.pump();
    expect(traits.saves, <Map<String, bool>>[
      <String, bool>{
        'single_parent': true,
        'student_abroad': true,
        'alone': false,
      },
    ]);
    expect(tester.takeException(), isNull);
  });

  test('the door gets trait.set and trait.end for the own member', () async {
    final sent = <Map<String, dynamic>>[];
    final client = SupabaseClient(
      'http://localhost',
      'anon',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        Object body = <String, dynamic>{'ok': true};
        if (request.url.path.endsWith('/zad_household_members')) {
          expect(request.url.queryParameters['kind'], 'eq.self');
          body = <Map<String, dynamic>>[
            <String, dynamic>{'id': 'me'},
          ];
        } else if (request.url.path.endsWith('/zad_household_traits')) {
          expect(request.url.queryParameters['ends_on'], 'is.null');
          body = <Map<String, dynamic>>[
            <String, dynamic>{'trait': 'alone'},
          ];
        } else {
          expect(request.url.path, endsWith('/rpc/zad_commit_my_intent'));
          sent.add(jsonDecode(request.body) as Map<String, dynamic>);
        }
        return http.Response(
          jsonEncode(body),
          200,
          headers: <String, String>{'content-type': 'application/json'},
          request: request,
        );
      }),
    );
    addTearDown(client.dispose);
    final repository = SupabaseHouseholdTraitsRepository(client);
    expect(await repository.open(), <String>{'alone'});
    await repository.save(<String, bool>{'newlywed': true, 'alone': false});
    expect(sent.map((s) => s['p_kind']), <String>['trait.set', 'trait.end']);
    expect(sent.first['p_payload'], <String, dynamic>{
      'member_id': 'me',
      'trait': 'newlywed',
      'source': 'said',
    });
    expect(sent.last['p_payload'], <String, dynamic>{
      'member_id': 'me',
      'trait': 'alone',
    });
    expect(sent.first['p_client_event_id'], isNotEmpty);
  });
}
