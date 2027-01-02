import 'package:bottles_up_user/site/models/vip.dart';
import 'package:bottles_up_user/site/services/vip_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_website.dart';
import '../support/website_files.dart';

Map<String, dynamic> membership({String id = 'm1', String status = 'active', List<Map<String, dynamic>>? perks, Map<String, dynamic> extra = const {}}) => {
      'member_id': id,
      'venue_id': 'v1',
      'venue_name': 'Club A',
      'venue_image': null,
      'tier': 'Gold',
      'status': status,
      'since': '2026-03-01',
      'valid_until': null,
      'credential_code': 'AB12CD34',
      'host': 'Marco',
      'perks': perks ??
          [
            {'perk_id': 'k1', 'kind': 'entry', 'label': 'Skip the line', 'max_uses': null, 'period': 'night', 'used': 0},
            {'perk_id': 'k2', 'kind': 'service', 'label': 'Welcome bottle', 'max_uses': 2, 'period': 'night', 'used': 2},
            {'perk_id': 'k3', 'kind': 'discount', 'label': '10% off bottles', 'max_uses': 3, 'period': 'total', 'used': 1},
          ],
      ...extra,
    };

void main() {
  test('reads a membership and counts what is left', () {
    final m = parseVipMemberships([membership()]).single;
    expect((m.venueName, m.tier, m.code, m.host, m.upcoming), ('Club A', 'Gold', 'AB12CD34', 'Marco', false));
    expect(m.since, DateTime(2026, 3, 1));
    expect(m.perks.map((p) => p.leftLine), ['No limit', '0 of 2 left tonight', '2 of 3 left in total']);
    expect(m.perks.map((p) => p.status), ['Ready', 'Used tonight', 'Ready']);
    expect(m.ready, 2);
  });

  test('a perk used up for good says so, and more uses than allowed never shows below zero', () {
    final p = parseVipMemberships([membership(perks: [{'perk_id': 'k', 'kind': 'service', 'label': 'X', 'max_uses': 1, 'period': 'total', 'used': 4}])]).single.perks.single;
    expect((p.status, p.left), ('Used up', 0));
  });

  test('nothing is ready before the membership starts', () {
    expect(parseVipMemberships([membership(status: 'upcoming')]).single.ready, 0);
  });

  test('rows that cannot be trusted are dropped', () {
    final list = parseVipMemberships([
      membership(id: 'ok'),
      membership(extra: {'credential_code': ''}),
      membership(extra: {'venue_name': null}),
      'rubbish',
      membership(id: 'noperks', perks: [{'kind': 'entry'}]),
    ]);
    expect(list.map((m) => m.id), ['ok', 'noperks']);
    expect(list.last.perks, isEmpty);
    expect(parseVipMemberships({'no': 'list'}), isEmpty);
  });

  group('against the website', skip: websiteIsHere ? null : websiteMissing, () {
    test('the function exists, takes nothing, and answers every field the app reads', () async {
      final site = FakeWebsite();
      site.rpcs['vip_mine'] = (_) => ok([membership()]);
      await VipService(site.client).mine();
      expect(sqlFunctionParams('vip_mine'), isEmpty);
      expect(site.rpcRequests.single.body, isEmpty);
      final sql = migrationCode('vip_mine');
      for (final key in [...membership().keys, ...(membership()['perks'] as List).first.keys]) {
        expect(sql, contains("'$key'"), reason: 'vip_mine no longer answers $key');
      }
    });

    test('it matches only a confirmed address and never hands out the venue\'s private notes', () {
      final sql = migrationCode('vip_mine');
      expect(sql, contains('email_confirmed_at is not null'));
      for (final private in ['m.notes', 'm.preferences', 'm.phone', "'email'"]) {
        expect(sql, isNot(contains(private)));
      }
    });
  });
}
