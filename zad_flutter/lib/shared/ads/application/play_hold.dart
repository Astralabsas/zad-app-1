/// No full-screen ad while a game is on screen (owner 1/12): leaving the app
/// mid-round and coming back later is still mid-round.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// How many game screens are open.
class PlayHold {
  int _open = 0;

  /// A game is on screen.
  bool get playing => _open > 0;

  /// A game screen opened.
  void enter() => _open++;

  /// A game screen closed.
  void leave() => _open--;
}

/// The one count.
final playHoldProvider = Provider<PlayHold>((ref) => PlayHold());

/// On a game screen's state: full-screen ads wait while it is mounted.
mixin AdFreePlay<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  late final PlayHold _hold;

  @override
  void initState() {
    super.initState();
    _hold = ref.read(playHoldProvider)..enter();
  }

  @override
  void dispose() {
    _hold.leave();
    super.dispose();
  }
}
