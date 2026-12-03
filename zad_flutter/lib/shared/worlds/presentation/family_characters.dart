/// A family member with no photo is drawn as one of the app's own characters,
/// never a letter: men zado with a shemagh, women fella, girls toota, boys
/// felfool with a mortarboard, elders maamoul. A photo or an emoji the person
/// chose always wins; the character only stands where there was none.
///
/// The server holds no gender or age, so the pick reads the role and kind,
/// then the family's own names for a person (بابا، ماما، جدو، تيتة…), then a
/// stable hash of the member id — the same person always gets the same
/// character.
library;

import 'package:flutter/material.dart';
import 'package:zad/shared/companion/domain/companion_catalog.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';
import 'package:zad/shared/worlds/domain/family_roster.dart';

// l10n: data-begin
const List<String> _elder = <String>[
  'جد',
  'جدو',
  'جدة',
  'جدتي',
  'تيتة',
  'ستو',
  'حاج',
];
const List<String> _woman = <String>[
  'ماما',
  'أمي',
  'ام',
  'أم',
  'ست',
  'مرات',
  'أخت',
  'اخت',
];
const List<String> _man = <String>[
  'بابا',
  'أبو',
  'ابو',
  'أبويا',
  'أخو',
  'اخو',
  'عمو',
  'خال',
];
// l10n: data-end

/// A stable non-negative number for [id] (not `hashCode`, which may change).
int _stable(String id) =>
    id.codeUnits.fold<int>(7, (a, c) => (a * 31 + c) & 0x7fffffff);

bool _says(String name, List<String> words) {
  final parts = name.trim().split(RegExp(r'\s+'));
  return parts.any(words.contains);
}

/// The look of [m].
CompanionLook familyCharacterLook(RosterMember m) {
  final even = _stable(m.id).isEven;
  if (m.kind == 'child' || m.role == 'child') {
    return even
        ? const CompanionLook(persona: CompanionPersona.toota)
        : const CompanionLook(
            persona: CompanionPersona.felfool,
            outfit: CompanionOutfit.gradCap,
          );
  }
  if (_says(m.name, _elder)) {
    return const CompanionLook(persona: CompanionPersona.maamoul);
  }
  final woman = _says(m.name, _woman) || (!_says(m.name, _man) && !even);
  return woman
      ? const CompanionLook(persona: CompanionPersona.fella)
      : const CompanionLook(outfit: CompanionOutfit.shemagh);
}

/// The character, still, in a circle of [size].
class FamilyCharacter extends StatelessWidget {
  /// Creates it.
  const new({required this.member, required this.size, super.key});

  /// Whose.
  final RosterMember member;

  /// The circle's diameter.
  final double size;

  @override
  Widget build(BuildContext context) {
    final look = familyCharacterLook(member);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: look.persona.body.withValues(alpha: 0.16),
      ),
      child: ClipOval(
        child: OverflowBox(
          maxWidth: size * 1.1,
          maxHeight: size * 1.1,
          child: CompanionOrb(look: look, size: size * 1.05, animated: false),
        ),
      ),
    );
  }
}
