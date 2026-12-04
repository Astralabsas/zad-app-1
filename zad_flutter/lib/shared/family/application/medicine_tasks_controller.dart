/// The open medicine refill tasks of the family, for the pharmacy screen and
/// the chat card: read from `family_chores`, kept fresh by the live channel
/// (`family_chores` in live_sync.dart), and changed only through the server's
/// functions — the chore answer (`zad_family_chore_respond`) and the refill
/// record (`zad_medicine_task_done`, queued in the outbox).
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/data/medicine_task_repository.dart';
import 'package:zad/shared/family/domain/family_life.dart';

/// What the screens read.
@immutable
class MedicineTasksView {
  /// Creates a view.
  const new({
    this.tasks = const <Chore>[],
    this.queued = const <String>{},
    this.isLoading = true,
  });

  /// The open refill tasks, oldest first.
  final List<Chore> tasks;

  /// Task ids whose done record is queued and not yet sent (no signal).
  final Set<String> queued;

  /// Whether the first read is out.
  final bool isLoading;

  /// Copy with changes.
  MedicineTasksView copyWith({
    List<Chore>? tasks,
    Set<String>? queued,
    bool? isLoading,
  }) => MedicineTasksView(
    tasks: tasks ?? this.tasks,
    queued: queued ?? this.queued,
    isLoading: isLoading ?? this.isLoading,
  );
}

/// Holds the open refill tasks.
class MedicineTasksController extends Notifier<MedicineTasksView> {
  @override
  MedicineTasksView build() {
    final familyId = ref.watch(
      familyControllerProvider.select((v) => v.family?.id),
    );
    if (familyId == null) return const MedicineTasksView(isLoading: false);
    unawaited(
      Future<void>.microtask(() {
        if (ref.mounted) unawaited(refresh());
      }),
    );
    return const MedicineTasksView();
  }

  /// Reads the tasks again; what is showing stays if the read fails.
  Future<void> refresh() async {
    final family = ref.read(familyControllerProvider).family;
    if (family == null) return;
    try {
      final repo = ref.read(medicineTaskRepositoryProvider);
      final rows = await repo.openTasks(family.id);
      if (!ref.mounted) return;
      final tasks = <Chore>[for (final r in rows) Chore.fromJson(r)];
      state = state.copyWith(
        tasks: tasks,
        queued: <String>{
          for (final t in tasks)
            if (repo.isQueued(t.id)) t.id,
        },
        isLoading: false,
      );
    } on Object {
      if (ref.mounted) state = state.copyWith(isLoading: false);
    }
  }

  /// Takes or turns down the task (the server's chore answer). True on ok.
  Future<bool> respond(
    Chore task, {
    required bool accept,
    String? reason,
  }) async {
    final ok = await ref
        .read(familyLifeControllerProvider.notifier)
        .respondToChore(task, accept: accept, reason: reason);
    await refresh();
    return ok;
  }

  /// Records the refill ([quantity] null: the server's suggestion). Queued,
  /// so it works offline: the card then says it is waiting to be sent.
  Future<bool> done(Chore task, {int? quantity}) async {
    final repo = ref.read(medicineTaskRepositoryProvider);
    try {
      final sent = await repo.done(task.id, quantity: quantity);
      if (!ref.mounted) return sent;
      if (!sent) {
        state = state.copyWith(queued: <String>{...state.queued, task.id});
      }
      unawaited(refresh());
      unawaited(ref.read(familyLifeControllerProvider.notifier).refresh());
      return sent;
    } on Object {
      return false;
    }
  }

  /// Takes the recorded refill back (`zad_agent_undo`). True on ok.
  Future<bool> undoDone(Chore task) async {
    try {
      final ok = await ref
          .read(medicineTaskRepositoryProvider)
          .undoDone(task.id);
      unawaited(refresh());
      unawaited(ref.read(familyLifeControllerProvider.notifier).refresh());
      return ok;
    } on Object {
      return false;
    }
  }
}

/// The family's open refill tasks.
final NotifierProvider<MedicineTasksController, MedicineTasksView>
medicineTasksControllerProvider =
    NotifierProvider<MedicineTasksController, MedicineTasksView>(
      MedicineTasksController.new,
    );
