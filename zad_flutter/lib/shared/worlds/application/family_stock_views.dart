/// The household stock summary and a far member's view, read from the server.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/domain/family_stock.dart';

/// `zad_view_family_stock()`; null on any failure, `ok: false` (a minor) — the
/// card then draws nothing.
final FutureProvider<FamilyStock?> familyStockProvider =
    FutureProvider.autoDispose<FamilyStock?>((ref) async {
      final raw = await ref
          .watch(worldViewsRepositoryProvider)
          .fetch('zad_view_family_stock');
      return FamilyStock.tryParse(raw);
    });

/// `zad_view_remote_member(p_subject)` by the member's account id; null on any
/// failure or `ok: false`.
final FutureProviderFamily<RemoteMemberView?, String> remoteMemberViewProvider =
    FutureProvider.autoDispose.family<RemoteMemberView?, String>((
      ref,
      userId,
    ) async {
      final raw = await ref
          .watch(worldViewsRepositoryProvider)
          .fetch(
            'zad_view_remote_member',
            params: <String, dynamic>{'p_subject': userId},
          );
      return RemoteMemberView.tryParse(raw);
    });
