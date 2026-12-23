/// The companion's names and words in the customer's language.
library;

import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/companion/domain/companion_catalog.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';

/// The character's name: the Latin spelling outside Arabic. [persona] is null
/// before the server answered, when everyone has زادو.
String companionName(ZadL10n l, CompanionPersona? persona) {
  final p = persona ?? CompanionPersona.zado;
  return l.localeName.startsWith('ar') ? p.name : p.latin;
}

/// What a growth stage is called.
String companionStageName(ZadL10n l, CompanionStage s) => switch (s) {
  CompanionStage.seed => l.petStageSeed,
  CompanionStage.sprout => l.petStageSprout,
  CompanionStage.little => l.petStageLittle,
  CompanionStage.companion => l.petStageCompanion,
  CompanionStage.sage => l.petStageSage,
};

/// What changed in a growth stage.
String companionStageLine(ZadL10n l, CompanionStage s) => switch (s) {
  CompanionStage.seed => l.petStageSeedLine,
  CompanionStage.sprout => l.petStageSproutLine,
  CompanionStage.little => l.petStageLittleLine,
  CompanionStage.companion => l.petStageCompanionLine,
  CompanionStage.sage => l.petStageSageLine,
};

/// The mood, as a screen reader says it.
String companionMoodText(ZadL10n l, CompanionState s) => switch (s) {
  CompanionState.idle => l.petMoodIdle,
  CompanionState.listening => l.petMoodListening,
  CompanionState.focused => l.petMoodFocused,
  CompanionState.speaking => l.petMoodSpeaking,
  CompanionState.happy => l.petMoodHappy,
  CompanionState.alert => l.petMoodAlert,
  CompanionState.celebrating => l.petMoodCelebrating,
  CompanionState.sad => l.petMoodSad,
  CompanionState.hungry => l.petMoodHungry,
  CompanionState.thirsty => l.petMoodThirsty,
  CompanionState.sleepy => l.petMoodSleepy,
};
