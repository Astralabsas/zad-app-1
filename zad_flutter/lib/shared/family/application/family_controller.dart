/// The family screen's state.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/inventory/application/shopping_controller.dart';

/// What the screen draws.
class FamilyView {
  /// Creates a view.
  const new({
    required this.status,
    required this.userId,
    this.isBusy = false,
    this.failure,
    this.joinRequestSent = false,
    this.requests = const <JoinRequest>[],
  });

  /// What the device knows.
  final FamilyStatus status;

  /// The signed-in account, to find its own row.
  final String userId;

  /// Whether a change is in flight.
  final bool isBusy;

  /// Why the last change did not happen.
  final FamilyFailure? failure;

  /// The public code was used and the admin has not answered yet.
  final bool joinRequestSent;

  /// Who waits for this admin's answer.
  final List<JoinRequest> requests;

  /// The family, when there is one.
  Family? get family => switch (status) {
    InFamily(:final family) => family,
    _ => null,
  };

  /// Whether the signed-in account runs the family.
  bool get isAdmin => family?.isAdmin(userId) ?? false;

  /// A copy with the given fields replaced.
  FamilyView copyWith({
    FamilyStatus? status,
    bool? isBusy,
    FamilyFailure? failure,
    bool clearFailure = false,
    bool? joinRequestSent,
    List<JoinRequest>? requests,
  }) => FamilyView(
    status: status ?? this.status,
    userId: userId,
    isBusy: isBusy ?? this.isBusy,
    failure: clearFailure ? null : (failure ?? this.failure),
    joinRequestSent: joinRequestSent ?? this.joinRequestSent,
    requests: requests ?? this.requests,
  );
}

/// Holds the family and changes it.
class FamilyController extends Notifier<FamilyView> {
  @override
  FamilyView build() {
    final repo = ref.read(familyRepositoryProvider);
    unawaited(Future<void>.microtask(() => ref.mounted ? refresh() : null));
    return FamilyView(
      status: repo.cached(),
      userId: ref.read(signedInUserIdProvider)() ?? '',
    );
  }

  /// Reads the membership again. Keeps what is on screen if that fails.
  Future<void> refresh() async {
    try {
      final repo = ref.read(familyRepositoryProvider);
      final status = await repo.refresh();
      if (ref.mounted) {
        state = state.copyWith(
          status: status,
          joinRequestSent: status is InFamily ? false : null,
        );
      }
      await _loadRequests();
    } on Object {
      // The cached family stays: a dead network never empties the screen.
    }
  }

  Future<void> _loadRequests() async {
    if (!ref.mounted || !state.isAdmin) return;
    try {
      final list = await ref.read(familyRepositoryProvider).joinRequests();
      if (ref.mounted) state = state.copyWith(requests: list);
    } on Object {
      // Requests are a bonus on the screen; the family itself still shows.
    }
  }

  /// An admin answers a join request; [kind] is the member's kind on approval.
  Future<bool> decideJoin(
    JoinRequest request, {
    required bool approve,
    String? kind,
  }) async {
    final ok = await _change(
      () => ref
          .read(familyRepositoryProvider)
          .decideJoin(request, approve: approve, kind: kind),
    );
    if (ok) await _loadRequests();
    return ok;
  }

  /// Starts a family.
  Future<bool> create({String? alias}) => _change(
    () => ref.read(familyRepositoryProvider).create(alias: alias),
    householdChanged: true,
  );

  /// Joins one by code.
  Future<bool> join({required String code, String? alias}) async {
    var sent = false;
    final ok = await _change(() async {
      final family = await ref
          .read(familyRepositoryProvider)
          .join(code: code, alias: alias);
      sent = family == null;
      return family;
    }, householdChanged: true);
    if (ok && sent && ref.mounted) {
      state = state.copyWith(joinRequestSent: true);
    }
    return ok;
  }

  /// Leaves it.
  Future<bool> leave() => _change(
    () => ref.read(familyRepositoryProvider).leave(),
    householdChanged: true,
  );

  /// Changes a member's role.
  Future<bool> setRole(FamilyMember member, FamilyRole role) =>
      _change(() => ref.read(familyRepositoryProvider).setRole(member, role));

  /// Switches a member's Child Mode.
  Future<bool> setChildMode(FamilyMember member, {required bool on}) => _change(
    () => ref.read(familyRepositoryProvider).setChildMode(member, on: on),
  );

  /// Gives a member (usually oneself) a new name and picture.
  Future<bool> updateIdentity(
    FamilyMember member, {
    required String alias,
    required String? avatarEmoji,
  }) => _change(
    () => ref
        .read(familyRepositoryProvider)
        .updateIdentity(member, alias: alias, avatarEmoji: avatarEmoji),
  );

  /// Removes a member.
  Future<bool> remove(FamilyMember member) =>
      _change(() => ref.read(familyRepositoryProvider).remove(member));

  /// Mints a new invite code.
  Future<bool> rotateInviteCode() =>
      _change(() => ref.read(familyRepositoryProvider).rotateInviteCode());

  Future<bool> _change(
    Future<Object?> Function() action, {
    bool householdChanged = false,
  }) async {
    if (state.isBusy) return false;
    state = state.copyWith(isBusy: true, clearFailure: true);
    try {
      await action();
      if (!ref.mounted) return true;
      state = state.copyWith(
        status: ref.read(familyRepositoryProvider).cached(),
        isBusy: false,
      );
      if (householdChanged) {
        // The pantry and the shopping list are shared with the family, so
        // joining or leaving changes which rows this account sees.
        ref
          ..invalidate(pantryControllerProvider)
          ..invalidate(shoppingControllerProvider);
      }
      return true;
    } on Object catch (e) {
      if (ref.mounted) {
        state = state.copyWith(
          isBusy: false,
          failure: FamilyRepository.failureOf(e),
        );
      }
      return false;
    }
  }
}

/// The family.
final familyControllerProvider = NotifierProvider<FamilyController, FamilyView>(
  FamilyController.new,
);
