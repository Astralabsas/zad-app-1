import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/features/home/application/home_mode.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';

class _Fam extends FamilyController {
  new(this.year);
  final int? year;

  @override
  FamilyView build() => FamilyView(
    status: InFamily(
      Family(
        id: 'f',
        inviteCode: '',
        members: <FamilyMember>[
          FamilyMember(
            id: 'm',
            userId: 'u1',
            role: FamilyRole.admin,
            alias: 'a',
            birthYear: year,
          ),
        ],
      ),
    ),
    userId: 'u1',
  );
}

// No box under a unit test: the flag lives in memory.
class _Mem extends HomeModeSuggested {
  @override
  void done() => state = true;
}

ProviderContainer _c(int? year) => ProviderContainer(
  overrides: [
    familyControllerProvider.overrideWith(() => _Fam(year)),
    homeModeSuggestedProvider.overrideWith(_Mem.new),
    nowProvider.overrideWithValue(() => DateTime(2026, 12, 14)),
  ],
);

void main() {
  test('suggests simple at 60 or more, once', () {
    final c = _c(1966);
    addTearDown(c.dispose);
    expect(c.read(homeModeProvider), HomeMode.current);
    expect(c.read(homeModeSuggestProvider), isTrue);
    c.read(homeModeSuggestedProvider.notifier).done();
    expect(c.read(homeModeSuggestProvider), isFalse);
  });

  test('nothing under 60 or without a birth year', () {
    for (final year in <int?>[1967, 1990, null]) {
      final c = _c(year);
      addTearDown(c.dispose);
      expect(c.read(homeModeSuggestProvider), isFalse, reason: '$year');
    }
  });
}
