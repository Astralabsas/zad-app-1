/// The parent's weekly reports, read once per visit.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/family/data/parent_digest_remote.dart';
import 'package:zad/shared/family/domain/parent_digest.dart';

/// The remote; a test overrides it with a fake.
final parentDigestRemoteProvider = Provider<ParentDigestRemote>(
  (ref) => SupabaseParentDigestRemote(ref.watch(supabaseClientProvider)),
);

/// The newest reports, `week_start` descending.
final FutureProvider<List<ParentDigest>> parentDigestsProvider =
    FutureProvider.autoDispose<List<ParentDigest>>(
      (ref) => ref.watch(parentDigestRemoteProvider).fetchRecent(),
    );
