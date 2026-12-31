import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:zad/core/update/app_updater.dart';

class _Play implements PlayUpdates {
  new({
    this.availability = UpdateAvailability.updateAvailable,
    this.priority = 0,
    this.installStatus = InstallStatus.unknown,
    this.error,
    this.gate,
  });

  final UpdateAvailability availability;
  final int priority;
  InstallStatus installStatus;
  final Exception? error;
  final Completer<void>? gate;
  final List<String> calls = <String>[];

  @override
  Future<AppUpdateInfo> check() async {
    calls.add('check');
    if (gate case final Completer<void> g) await g.future;
    if (error case final Exception e) throw e;
    return AppUpdateInfo(
      updateAvailability: availability,
      immediateUpdateAllowed: true,
      immediateAllowedPreconditions: null,
      flexibleUpdateAllowed: true,
      flexibleAllowedPreconditions: null,
      availableVersionCode: 30,
      installStatus: installStatus,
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
  Future<List<String>> run(_Play play) async {
    await AppUpdater(play).check();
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

  test('priority 0 only downloads', () async {
    expect(await run(_Play()), <String>['check', 'flexible']);
  });

  for (final availability in <UpdateAvailability>[
    UpdateAvailability.updateAvailable,
    UpdateAvailability.developerTriggeredUpdateInProgress,
  ]) {
    test('one already downloaded installs at start ($availability)', () async {
      final play = _Play(
        availability: availability,
        installStatus: InstallStatus.downloaded,
      );
      expect(await run(play), <String>['check', 'complete']);
    });
  }

  test('no update does nothing', () async {
    final play = _Play(availability: UpdateAvailability.updateNotAvailable);
    expect(await run(play), <String>['check']);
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

  test('short absence does not trigger a second check', () async {
    final play = _Play();
    final updater = AppUpdater(play);
    await updater.check();
    await updater.onResume(away: const Duration(minutes: 29));
    expect(play.calls, <String>['check', 'flexible']);
  });

  test('30 minutes away checks again', () async {
    final play = _Play();
    final updater = AppUpdater(play);
    await updater.check();
    await updater.onResume(away: AppUpdater.minAbsence);
    expect(play.calls, <String>['check', 'flexible', 'check', 'flexible']);
  });

  test('a downloaded update installs on a long resume', () async {
    final play = _Play();
    final updater = AppUpdater(play);
    await updater.check();
    play.installStatus = InstallStatus.downloaded;
    await updater.onResume(away: AppUpdater.minAbsence);
    expect(play.calls, <String>['check', 'flexible', 'check', 'complete']);
  });

  test('two overlapping calls run only one check', () async {
    final gate = Completer<void>();
    final play = _Play(gate: gate);
    final updater = AppUpdater(play);
    final first = updater.check();
    final second = updater.onResume(away: AppUpdater.minAbsence);
    gate.complete();
    await Future.wait<void>(<Future<void>>[first, second]);
    expect(play.calls, <String>['check', 'flexible']);
  });
}
