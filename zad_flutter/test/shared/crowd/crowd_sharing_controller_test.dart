// E32: the crowd-sharing switch shows the server's value, and a save that the
// server did not keep leaves the switch where it was.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/crowd/application/crowd_sharing_controller.dart';
import 'package:zad/shared/crowd/data/crowd_sharing_remote.dart';

/// The server says sharing is on, and refuses every write.
class _Unreachable implements CrowdSharingRemote {
  @override
  Future<bool> read() async => true;

  @override
  Future<bool> write({required bool on}) async =>
      throw StateError('no network');
}

void main() {
  test('a failed save does not pretend the switch moved', () async {
    final container = ProviderContainer(
      overrides: <Override>[
        crowdSharingRemoteProvider.overrideWithValue(_Unreachable()),
      ],
    );
    addTearDown(container.dispose);

    container.read(crowdSharingControllerProvider);
    await Future<void>.delayed(Duration.zero);
    expect(container.read(crowdSharingControllerProvider).sharing, isTrue);

    final kept = await container
        .read(crowdSharingControllerProvider.notifier)
        .setSharing(on: false);

    expect(kept, isFalse);
    final after = container.read(crowdSharingControllerProvider);
    expect(after.sharing, isTrue, reason: 'still the server value');
    expect(after.saving, isFalse);
  });
}
