// The daily free cap answers 200 `{needs_ad_credit: true, reply}` with no
// `entitlement` block (zad-brain). It has to become the same lock the chat's
// ad card is drawn from.

import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/chat/domain/agent_turn.dart';

void main() {
  test('needs_ad_credit becomes an ad-able lock', () {
    final turn = AgentTurn.fromJson(<String, dynamic>{
      'ok': true,
      'rate_limited': true,
      'needs_ad_credit': true,
      'reply': 'خلصت رسايل النهارده',
    });
    expect(turn.lock, isNotNull);
    expect(turn.lock!.isDailyCap, isTrue);
    expect(turn.lock!.adCanHelp, isTrue);
    expect(turn.reply, 'خلصت رسايل النهارده');
    // Survives the cache.
    expect(AgentLock.fromJson(turn.lock!.toJson())!.isDailyCap, isTrue);
  });

  test('an entitlement block wins over the flag', () {
    final turn = AgentTurn.fromJson(<String, dynamic>{
      'reply': 'x',
      'needs_ad_credit': true,
      'entitlement': <String, dynamic>{
        'allowed': false,
        'reason': 'quota_exhausted',
      },
    });
    expect(turn.lock!.reason, 'quota_exhausted');
    expect(turn.lock!.adCanHelp, isFalse);
  });

  test('an ordinary turn has no lock', () {
    expect(AgentTurn.fromJson(<String, dynamic>{'reply': 'تمام'}).lock, isNull);
  });
}
