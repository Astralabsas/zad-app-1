import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_extras.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';

class _Family extends FamilyController {
  @override
  FamilyView build() => const FamilyView(
    status: InFamily(
      Family(
        id: 'f1',
        inviteCode: 'ZAD-1',
        members: <FamilyMember>[
          FamilyMember(
            id: 'm1',
            userId: 'mom',
            role: FamilyRole.admin,
            alias: 'ماما',
          ),
          FamilyMember(
            id: 'm2',
            userId: 'dad',
            role: FamilyRole.member,
            alias: 'بابا',
          ),
        ],
      ),
    ),
    userId: 'mom',
  );
}

void main() {
  late ZadL10n l;
  setUpAll(() async => l = await ZadL10n.delegate.load(const Locale('ar')));

  Future<void> pump(
    WidgetTester tester, {
    required ValueChanged<bool> onRecurring,
    required ValueChanged<String?> onMember,
    required ValueChanged<String> onCategory,
  }) => tester.pumpWidget(
    ProviderScope(
      overrides: [familyControllerProvider.overrideWith(_Family.new)],
      child: MaterialApp(
        theme: ZadTheme.light(),
        locale: const Locale('ar'),
        localizationsDelegates: ZadL10n.localizationsDelegates,
        supportedLocales: ZadL10n.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: PharmacyExtras(
              ingredient: TextEditingController(),
              dosage: TextEditingController(),
              recurring: false,
              onRecurring: onRecurring,
              member: null,
              onMember: onMember,
              category: 'عام',
              onCategory: onCategory,
            ),
          ),
        ),
      ),
    ),
  );

  testWidgets('the ongoing-medicine checkbox reports the new flag', (
    tester,
  ) async {
    final flags = <bool>[];
    await pump(
      tester,
      onRecurring: flags.add,
      onMember: (_) {},
      onCategory: (_) {},
    );
    await tester.tap(find.text(l.phChronic));
    await tester.pump();
    expect(flags, [true]);
  });

  testWidgets('a category chip reports the category it names', (tester) async {
    final chosen = <String>[];
    await pump(
      tester,
      onRecurring: (_) {},
      onMember: (_) {},
      onCategory: chosen.add,
    );
    await tester.tap(find.text('مسكن'));
    await tester.pump();
    expect(chosen, ['مسكن']);
  });

  testWidgets('a family member picked in the dropdown is reported by id', (
    tester,
  ) async {
    final members = <String?>[];
    await pump(
      tester,
      onRecurring: (_) {},
      onMember: members.add,
      onCategory: (_) {},
    );
    await tester.tap(find.byType(DropdownButtonFormField<String?>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('بابا').last);
    await tester.pumpAndSettle();
    expect(members, ['m2']);
  });
}
