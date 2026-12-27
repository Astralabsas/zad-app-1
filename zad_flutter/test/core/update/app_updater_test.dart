import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:zad/core/update/app_updater.dart';

class _Play implements PlayUpdates {
  new({
    this.availability = UpdateAvailability.updateAvailable,
    this.priority = 0,
    this.error,
  });

  final UpdateAvailability availability;
  final int priority;
  final Exception? error;
  final List<String> calls = <String>[];

  @override
  Future<AppUpdateInfo> check() async {
    calls.add('check');
    if (error case final Exception e) throw e;
    return AppUpdateInfo(
      updateAvailability: availability,
      immediateUpdateAllowed: true,
      immediateAllowedPreconditions: null,
      flexibleUpdateAllowed: true,
      flexibleAllowedPreconditions: null,
      availableVersionCode: 30,
      installStatus: InstallStatus.unknown,
      packageName: 'com.aistudio.zad.wrtqvx',
      clientVersionStalenessDays: null,
      updatePriority: priority,
    );
  }

  @override
  Future<AppUpdateResult> immediate() async {
    calls.add('immediate');
    return AppUpdateResult.success;
  }

  @override
  Future<AppUpdateResult> startFlexible() async {
    calls.add('flexible');
    return AppUpdateResult.success;
  }

  @override
  Future<void> completeFlexible() async => calls.add('complete');
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  void background() {
    binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
      ..handleAppLifecycleStateChanged(AppLifecycleState.paused)
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  }

  Future<List<String>> run(_Play play) async {
    final updater = AppUpdater(play);
    addTearDown(updater.dispose);
    await updater.check();
    return play.calls;
  }

  test('priority 5 takes the whole screen', () async {
    expect(await run(_Play(priority: 5)), <String>['check', 'immediate']);
  });

  test('an update already in progress resumes it', () async {
    final play = _Play(
      availability: UpdateAvailability.developerTriggeredUpdateInProgress,
    );
    expect(await run(play), <String>['check', 'immediate']);
  });

  test('priority 0 downloads, installs only once backgrounded', () async {
    final play = _Play();
    expect(await run(play), <String>['check', 'flexible']);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    expect(play.calls, <String>['check', 'flexible']);
    background();
    background();
    expect(play.calls, <String>['check', 'flexible', 'complete']);
  });

  test('no update does nothing', () async {
    final play = _Play(availability: UpdateAvailability.updateNotAvailable);
    expect(await run(play), <String>['check']);
    background();
    expect(play.calls, <String>['check']);
  });

  test('a phone without Play is left alone', () async {
    final play = _Play(error: Exception('no Play'));
    expect(await run(play), <String>['check']);
  });

  test('checks once', () async {
    final play = _Play(priority: 5);
    final updater = AppUpdater(play);
    await updater.check();
    await updater.check();
    expect(play.calls, <String>['check', 'immediate']);
  });
}
