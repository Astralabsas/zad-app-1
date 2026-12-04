// The zad_view_* answers read defensively: hidden (null) fields, ok:false, a
// minor's refusal, the repository's short cache and its fail-soft.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/generated/zad_views.g.dart' show ZadViewAction;
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/domain/family_roster.dart';
import 'package:zad/shared/worlds/domain/world_view.dart';

Map<String, dynamic> _pantry() => <String, dynamic>{
  'ok': true,
  'view': 'pantry',
  'numbers': <String, dynamic>{
    'low_stock': <String, dynamic>{'value': 4, 'source': 'x'},
    'runs_out_48h': <String, dynamic>{'value': null, 'source': 'x'},
    'expiring_7d': 'garbage',
  },
  'promise_48h': <dynamic>[
    <String, dynamic>{'id': 'a', 'name': 'حليب', 'days_left': 1.5},
    <String, dynamic>{'id': 'b'},
    'junk',
  ],
  'items': <dynamic>[
    <String, dynamic>{'id': 'c', 'name': 'رز', 'level': 'out'},
    <String, dynamic>{'id': 'd', 'name': 'سكر', 'level': 'weird'},
  ],
  'available_actions': <dynamic>[
    <String, dynamic>{'id': 'add_pantry_item', 'label': 'ضيف'},
    <String, dynamic>{'id': 'from_the_future', 'label': 'جديد'},
  ],
};

void main() {
  group('WorldView.tryParse', () {
    test('reads numbers, rows and actions; junk and hidden read as null', () {
      final v = WorldView.tryParse(_pantry())!;
      expect(v.n('low_stock'), 4);
      expect(v.n('runs_out_48h'), isNull);
      expect(v.n('expiring_7d'), isNull);
      expect(v.n('missing'), isNull);
      expect(v.promise48h.map((r) => r.name), <String>['حليب']);
      expect(v.promise48h.single.daysLeft, 1.5);
      expect(v.items.first.level, WorldLevel.out);
      expect(v.items.last.level, WorldLevel.ok);
      expect(v.actions.first.id, ZadViewAction.addPantryItem);
      expect(v.actions.last.id, isNull);
    });

    test('ok:false, a minor and non-maps read as no view', () {
      expect(WorldView.tryParse(<String, dynamic>{'ok': false}), isNull);
      expect(
        WorldView.tryParse(<String, dynamic>{
          'ok': false,
          'reason': 'minor_no_pharmacy',
        }),
        isNull,
      );
      expect(WorldView.tryParse(null), isNull);
      expect(WorldView.tryParse('x'), isNull);
    });

    test('next_dose', () {
      final v = WorldView.tryParse(<String, dynamic>{
        'ok': true,
        'next_dose': <String, dynamic>{
          'name': 'بنادول',
          'at': '2026-11-29T08:00:00Z',
        },
      })!;
      expect(v.nextDose!.name, 'بنادول');
      expect(v.nextDose!.at, isNotNull);
      expect(
        WorldView.tryParse(<String, dynamic>{'ok': true, 'next_dose': null})!
            .nextDose,
        isNull,
      );
    });
  });

  group('FamilyRoster.tryParse', () {
    test('url vs emoji, hidden counts stay null', () {
      final r = FamilyRoster.tryParse(<String, dynamic>{
        'ok': true,
        'members': <dynamic>[
          <String, dynamic>{
            'id': 'm1',
            'user_id': 'u1',
            'is_me': true,
            'name': ' بابا ',
            'kind': 'adult',
            'role': 'admin',
            'avatar': 'https://x.test/a.png',
            'last_seen_at': '2026-11-29T10:00:00Z',
            'missed_doses': 2,
            'open_tasks': 0,
          },
          <String, dynamic>{
            'id': 'm2',
            'name': 'ماما',
            'avatar': '🦊',
            'missed_doses': null,
            'open_tasks': null,
          },
          <String, dynamic>{'name': 'no id'},
        ],
      })!;
      expect(r.members, hasLength(2));
      expect(r.members[0].avatarIsUrl, isTrue);
      expect(r.members[0].name, 'بابا');
      expect(r.members[0].openTasks, 0);
      expect(r.members[1].avatarIsUrl, isFalse);
      expect(r.members[1].avatar, '🦊');
      expect(r.members[1].missedDoses, isNull);
      expect(r.members[1].lastSeenAt, isNull);
      expect(r.byId('m2')!.role, 'member');
    });

    test('ok:false, empty and malformed read as null', () {
      expect(FamilyRoster.tryParse(<String, dynamic>{'ok': false}), isNull);
      expect(
        FamilyRoster.tryParse(<String, dynamic>{
          'ok': true,
          'members': <dynamic>[],
        }),
        isNull,
      );
      expect(FamilyRoster.tryParse(<String, dynamic>{'ok': true}), isNull);
    });
  });

  group('providers', () {
    ProviderContainer make(WorldRpc rpc, {DateTime Function()? now}) {
      final c = ProviderContainer(
        overrides: [
          worldRpcProvider.overrideWithValue(rpc),
          nowProvider.overrideWithValue(now ?? DateTime.now),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    test('pantry view parses the RPC answer', () async {
      final c = make((fn, p) async {
        expect(fn, 'zad_view_pantry');
        return _pantry();
      });
      expect((await c.read(pantryViewProvider.future))!.n('low_stock'), 4);
    });

    test('an RPC that throws is null, not an error', () async {
      final c = make((fn, p) async => throw Exception('function not found'));
      expect(await c.read(pantryViewProvider.future), isNull);
      expect(await c.read(familyRosterProvider.future), isNull);
      expect(await c.read(moneyViewProvider.future), isNull);
    });

    test('pharmacy minor is null', () async {
      final c = make(
        (fn, p) async => <String, dynamic>{
          'ok': false,
          'reason': 'minor_no_pharmacy',
        },
      );
      expect(await c.read(pharmacyViewProvider.future), isNull);
    });

    test('money reads ViewNumbers; ok:false is null', () async {
      final c = make(
        (fn, p) async => <String, dynamic>{
          'ok': true,
          'numbers': <String, dynamic>{
            'available': <String, dynamic>{'value': 1200, 'source': 's'},
            'daily_allowance_left': <String, dynamic>{
              'value': null,
              'source': 's',
            },
          },
        },
      );
      final v = (await c.read(moneyViewProvider.future))!;
      expect(v.available!.value, 1200);
      expect(v.dailyAllowanceLeft!.value, isNull);
      final off = make((fn, p) async => <String, dynamic>{'ok': false});
      expect(await off.read(moneyViewProvider.future), isNull);
    });

    test('member view passes p_member_id', () async {
      Map<String, dynamic>? seen;
      final c = make((fn, p) async {
        seen = p;
        return <String, dynamic>{'ok': true, 'numbers': <String, dynamic>{}};
      });
      await c.read(memberViewProvider('m9').future);
      expect(seen, <String, dynamic>{'p_member_id': 'm9'});
    });

    test('answers are reused for the ttl, then asked again', () async {
      var calls = 0;
      var t = DateTime(2026, 11, 29, 10);
      final c = make((fn, p) async {
        calls++;
        return _pantry();
      }, now: () => t);
      final repo = c.read(worldViewsRepositoryProvider);
      await repo.fetch('zad_view_pantry');
      await repo.fetch('zad_view_pantry');
      expect(calls, 1);
      t = t.add(kWorldViewTtl + const Duration(seconds: 1));
      await repo.fetch('zad_view_pantry');
      expect(calls, 2);
      await repo.fetch('zad_view_pantry', force: true);
      expect(calls, 3);
    });
  });
}
