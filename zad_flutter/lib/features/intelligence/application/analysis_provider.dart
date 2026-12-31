/// The analysis page's answer for a period of `days`.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:zad/features/intelligence/domain/analysis_view.dart';
import 'package:zad/shared/worlds/application/world_views.dart';

/// The server function.
const String kAnalysisFn = 'zad_view_analysis';

/// Null when offline, refused or not deployed yet.
final FutureProviderFamily<AnalysisView?, int> analysisProvider = FutureProvider
    .autoDispose
    .family<AnalysisView?, int>(
      (ref, days) async => AnalysisView.tryParse(
        await ref
            .watch(worldViewsRepositoryProvider)
            .fetch(kAnalysisFn, params: <String, dynamic>{'p_days': days}),
      ),
    );
