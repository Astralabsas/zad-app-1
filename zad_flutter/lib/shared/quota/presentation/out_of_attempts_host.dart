/// Opens the out-of-attempts sheet for the refusals that have no screen of
/// their own: a chat turn or a recording can be sent from many places
/// ([outOfAttemptsSignalProvider]).
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/edge_client.dart';
import 'package:zad/shared/quota/application/attempts_balance_provider.dart';
import 'package:zad/shared/quota/application/out_of_attempts_signal.dart';
import 'package:zad/shared/quota/domain/ad_kind.dart';
import 'package:zad/shared/quota/presentation/out_of_attempts_sheet.dart';

/// Sits once, in the shell.
class OutOfAttemptsHost extends ConsumerStatefulWidget {
  /// Creates it around [child].
  const new({required this.child, super.key});

  /// What it wraps.
  final Widget child;

  @override
  ConsumerState<OutOfAttemptsHost> createState() => _OutOfAttemptsHostState();
}

class _OutOfAttemptsHostState extends ConsumerState<OutOfAttemptsHost> {
  ProviderSubscription<OutOfAttempts?>? _heard;

  @override
  void initState() {
    super.initState();
    // A text AI answer refused for want of requests, from any screen: the
    // rewarded-video sheet opens over it. The screen's own retry button
    // sends the request again once the reward is in.
    onTextAttemptsRefused = () {
      if (mounted) unawaited(offerAdForRefusal(context, AdKind.text));
    };
    onPhotoCallFinished = () {
      if (mounted) ref.invalidate(attemptsBalanceProvider);
    };
    // On the container, not `ref.listen`: a screen pushed over the shell
    // pauses the shell's own listeners, and the chat is such a screen.
    _heard = ProviderScope.containerOf(context, listen: false).listen(
      outOfAttemptsSignalProvider,
      (_, next) {
        if (next == null || !mounted) return;
        unawaited(offerAdThenRetry(context, next.kind, next.resend));
      },
    );
  }

  @override
  void dispose() {
    onTextAttemptsRefused = null;
    onPhotoCallFinished = null;
    _heard?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
