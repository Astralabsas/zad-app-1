/// Reports ad failures to Sentry so a bad AdMob setup shows up without
/// someone reading logcat. Warning level, tags only, no personal data (no
/// user id, no ad unit id). Each (format, stage, code) is sent once per app
/// session to protect the Sentry quota; a breadcrumb is added every time.
/// Does nothing when Sentry is not enabled. Never touches reward logic.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

/// Where a failure happened.
enum AdFailureStage {
  /// The ad did not load.
  load,

  /// The ad failed while showing.
  show,

  /// No ad could be offered (SDK not ready, nothing loaded).
  unavailable,
}

const _maxMessage = 200;
final _unitId = RegExp(r'ca-app-pub-[\w~/-]+');
final _sentKeys = <String>{};

/// Test seam: whether Sentry is on.
@visibleForTesting
bool Function() adSentryEnabled = () => Sentry.isEnabled;
/// Test seam: sends the event.
@visibleForTesting
void Function(SentryEvent event) adSentrySend = (e) {
  unawaited(Sentry.captureEvent(e));
};
/// Test seam: adds the breadcrumb.
@visibleForTesting
void Function(Breadcrumb crumb) adSentryCrumb = (c) {
  unawaited(Sentry.addBreadcrumb(c));
};

/// Forgets what was already sent (tests only).
@visibleForTesting
void resetAdFailureReports() => _sentKeys.clear();

/// Reports one ad failure; see the library comment for the rules.
void reportAdFailure({
  required String format,
  required AdFailureStage stage,
  int? code,
  String? domain,
  String? message,
}) {
  try {
    if (!adSentryEnabled()) return;
    var text = (message ?? '').replaceAll(_unitId, '<unit>');
    if (text.length > _maxMessage) text = text.substring(0, _maxMessage);
    final tags = <String, String>{
      'ad_format': format,
      'ad_stage': stage.name,
      'ad_error_code': '${code ?? 'none'}',
      'ad_error_domain': domain ?? 'none',
    };
    adSentryCrumb(
      Breadcrumb(
        category: 'ads',
        message: '$format ${stage.name} failed (${tags['ad_error_code']})',
        level: SentryLevel.warning,
        data: tags,
      ),
    );
    if (!_sentKeys.add('$format|${stage.name}|${code ?? 'none'}')) return;
    adSentrySend(
      SentryEvent(
        level: SentryLevel.warning,
        message: SentryMessage('Ad $format ${stage.name} failed: $text'),
        tags: tags,
      ),
    );
  } on Object catch (e) {
    debugPrint('[ads] report failed: $e');
  }
}
