// M1.10: the phone is a child's only when an admin set `child_mode`; the role
// name alone no longer does it.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';

class _Family extends FamilyController {
  new(this.me);
  final FamilyMember me;

  @override
  FamilyView build() => FamilyView(
    status: InFamily(Family(id: 'f', inviteCode: 'c', members: [me])),
    userId: 'me',
  );
}

class _Kids extends KidsModeController {
  new({required this.pinUnlocked});
  final bool pinUnlocked;

  @override
  KidsModeState build() => (manual: false, pinUnlocked: pinUnlocked);
}

bool active(FamilyMember me, {bool pinUnlocked = false}) {
  final c = ProviderContainer(
    overrides: [
      familyControllerProvider.overrideWith(() => _Family(me)),
      kidsModeProvider.overrideWith(() => _Kids(pinUnlocked: pinUnlocked)),
    ],
  );
  addTearDown(c.dispose);
  return c.read(kidsModeActiveProvider);
}

FamilyMember member(FamilyRole role, {bool childMode = false}) => FamilyMember(
  id: 'm',
  userId: 'me',
  role: role,
  alias: 'x',
  childMode: childMode,
);

void main() {
  test('role child with the flag off is an adult', () {
    expect(active(member(FamilyRole.child)), isFalse);
  });

  test('the flag turns it on, whatever the role', () {
    expect(active(member(FamilyRole.member, childMode: true)), isTrue);
    expect(active(member(FamilyRole.child, childMode: true)), isTrue);
  });

  test('a PIN unlock still lifts it', () {
    expect(
      active(member(FamilyRole.child, childMode: true), pinUnlocked: true),
      isFalse,
    );
  });
}
