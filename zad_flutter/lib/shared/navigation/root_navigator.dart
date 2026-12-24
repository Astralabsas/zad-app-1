import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The app's own navigator, for what has to be said where no caller has a
/// context to give. `ZadApp` mounts it.
final rootNavigatorProvider = Provider<GlobalKey<NavigatorState>>(
  (ref) => GlobalKey<NavigatorState>(),
);
