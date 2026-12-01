/// The member's morning digest, read once per visit.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/family/data/morning_digest_remote.dart';
import 'package:zad/shared/family/domain/morning_digest.dart';

/// The remote; a test overrides it with a fake.
final morningDigestRemoteProvider = Provider<MorningDigestRemote>(
  (ref) => SupabaseMorningDigestRemote(ref.watch(supabaseClientProvider)),
);

/// The newest digest with a text, or null.
final FutureProvider<MorningDigest?> morningDigestProvider =
    FutureProvider.autoDispose<MorningDigest?>(
      (ref) => ref.watch(morningDigestRemoteProvider).fetchLatest(),
    );
