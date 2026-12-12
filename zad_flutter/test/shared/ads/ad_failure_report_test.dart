import 'package:flutter_test/flutter_test.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:zad/shared/ads/data/ad_failure_report.dart';

void main() {
  late List<SentryEvent> sent;
  late int crumbs;

  setUp(() {
    sent = [];
    crumbs = 0;
    resetAdFailureReports();
    adSentryEnabled = () => true;
    adSentrySend = sent.add;
    adSentryCrumb = (_) => crumbs++;
  });

  test('sends once per (format, stage, code), breadcrumb every time', () {
    for (var i = 0; i < 3; i++) {
      reportAdFailure(
        format: 'rewarded',
        stage: AdFailureStage.load,
        code: 3,
        domain: 'com.google.android.gms.ads',
        message: 'No fill',
      );
    }
    reportAdFailure(
      format: 'rewarded',
      stage: AdFailureStage.show,
      code: 3,
    );
    expect(sent, hasLength(2));
    expect(crumbs, 4);
    expect(sent.first.level, SentryLevel.warning);
    expect(sent.first.tags, {
      'ad_format': 'rewarded',
      'ad_stage': 'load',
      'ad_error_code': '3',
      'ad_error_domain': 'com.google.android.gms.ads',
    });
  });

  test('message is cut to 200 chars and unit ids are removed', () {
    reportAdFailure(
      format: 'rewarded',
      stage: AdFailureStage.show,
      code: 1,
      message: 'unit ca-app-pub-123/456 ${'x' * 500}',
    );
    final text = sent.single.message!.formatted;
    expect(text, isNot(contains('ca-app-pub')));
    expect(text.length, lessThan(240));
  });

  test('no-op when Sentry is not enabled', () {
    adSentryEnabled = () => false;
    reportAdFailure(
      format: 'rewarded',
      stage: AdFailureStage.load,
      code: 2,
    );
    expect(sent, isEmpty);
    expect(crumbs, 0);
  });
}
