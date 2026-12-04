/// The app's one [PetStage].
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/shared/companion/presentation/pet_stage.dart';

/// Kept for the life of the app.
final petStageProvider = Provider<PetStage>((ref) {
  final stage = PetStage();
  ref.onDispose(stage.dispose);
  return stage;
});
