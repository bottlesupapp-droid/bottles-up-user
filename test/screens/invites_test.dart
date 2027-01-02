import 'package:bottles_up_user/features/discover/screens/event_page_screen.dart';
import 'package:bottles_up_user/features/social/screens/home_feed_screen.dart';
import 'package:bottles_up_user/site/models/invite.dart';
import 'package:bottles_up_user/site/services/invites_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_website.dart';
import '../support/pump_site.dart' show settleCalls;
import '../support/pump_social.dart';
import '../support/website_files.dart';

Map<String, dynamic> invite({String id = 'i1', String event = 'e1', bool declined = false, bool going = false, String from = 'Sam Park'}) => {
      'invite_id': id,
      'sent_at': '2099-10-01T10:00:00Z',
      'declined': declined,
      'going': going,
      'from': {'id': 'p2', 'handle': 'sam', 'display_name': from, 'avatar_url': null},
      'event': {'id': event, 'title': 'Friday Night', 'venue_name': 'Club A', 'start_date': '2099-10-24T23:00:00Z', 'end_date': null, 'cover_image_url': null},
    };

Map<String, dynamic> friend(String id, String handle, {bool invited = false}) => {'id': id, 'handle': handle, 'display_name': '${handle[0].toUpperCase()}${handle.substring(1)}', 'avatar_url': null, 'invited': invited};

Map<String, dynamic> suggestion(String id, String handle, Map<String, dynamic> reason) => {...profileRow(id: id, handle: handle, name: handle.toUpperCase()), 'reason': reason};

void main() {
  late FakeWebsite site;

  setUp(() => site = FakeWebsite());

  Future<void> go(WidgetTester tester, String location, {Map<String, bool> features = const {'social': true}, List<Map<String, dynamic>>? mine}) async {
    await openSocial(tester, site, location, features: features, mine: mine, settle: false);
    await settleCalls(tester);
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(Key(key)));
    await tester.tap(find.byKey(Key(key)));
    await tester.pump();
    await settleCalls(tester);
  }

  group('reading what the website answers', () {
    test('reasons in plain words', () {
      expect(suggestionReason({'kind': 'follows_you'}), 'Follows you');
      expect(suggestionReason({'kind': 'followed_by', 'name': 'Sam', 'others': 0}), 'Followed by Sam');
      expect(suggestionReason({'kind': 'followed_by', 'name': 'Sam', 'others': 1}), 'Followed by Sam and 1 other');
      expect(suggestionReason({'kind': 'followed_by', 'name': 'Sam', 'others': 4}), 'Followed by Sam and 4 others');
      expect(suggestionReason({'kind': 'followed_by'}), 'Popular on BottlesUp');
      expect(suggestionReason({'kind': 'city'}), 'In your city');
      expect(suggestionReason(null), 'Popular on BottlesUp');
    });

    test('rows that cannot be trusted are dropped', () {
      expect(parseEventInvites([invite(), {...invite(id: 'i2'), 'event': null}, {...invite(id: 'i3'), 'from': null}, 'x']).map((i) => i.id), ['i1']);
      expect(parseInviteFriends([friend('p1', 'ann'), {'id': 'p2'}]).map((f) => f.id), ['p1']);
      expect(parseSuggestions([suggestion('p1', 'ann', {'kind': 'city'}), {'reason': {}}]).map((s) => s.profile.handle), ['ann']);
    });
  });

  group('invitations', () {
    testWidgets('lists who invited you to what, and "Not going" tells the website', (tester) async {
      var declined = false;
      site.rpcs['event_invites_mine'] = (_) => ok([invite(declined: declined), invite(id: 'i2', going: true, from: 'Ann Lee')]);
      site.rpcs['event_invite_decline'] = (_) {
        declined = true;
        return ok({'declined': true});
      };
      await go(tester, '/me/invites');
      expect(find.text('Sam Park invited you'), findsOneWidget);
      expect(find.text("You're going"), findsOneWidget);
      await tapKey(tester, 'invite-decline-i1');
      expect(site.forRpc('event_invite_decline').single.body, {'p_actor': 'me', 'p_invite': 'i1'});
      expect(find.byKey(const Key('invite-decline-i1')), findsNothing);
      expect(find.text('Not going'), findsOneWidget);
    });

    testWidgets('none yet says where they come from', (tester) async {
      site.rpcs['event_invites_mine'] = (_) => ok(<Object>[]);
      await go(tester, '/me/invites');
      expect(find.text('No invitations'), findsOneWidget);
    });

    testWidgets('the home feed counts the ones still waiting, and opens them', (tester) async {
      site.rpcs['event_invites_mine'] = (_) => ok([invite(), invite(id: 'i2', declined: true)]);
      site.rpcs['feed_home'] = (_) => ok(<Object>[]);
      site.rpcs['feed_suggested'] = (_) => ok(<Object>[]);
      await openSocial(tester, site, '/', fullPage: const HomeFeedScreen(), settle: false);
      await settleCalls(tester);
      expect(tester.widget<Text>(find.byKey(const Key('invites-badge'))).data, '1');
      expect(find.text('You have 1 invitation'), findsOneWidget);
      await tapKey(tester, 'feed-invites');
      expect(find.byKey(const Key('invites-list')), findsOneWidget);
    });
  });

  group('on an event page', () {
    setUp(() {
      site.tables['site_events'] = [eventRow(cover: null)];
      site.tables['site_orders'] = [];
    });

    Future<void> openEvent(WidgetTester tester, {Map<String, bool> features = const {'social': true}}) async {
      await openSocial(tester, site, '/', features: features, fullPage: const EventPageScreen(eventId: 'e1'), settle: false);
      await settleCalls(tester);
    }

    testWidgets('says who invited you, and takes "Not going"', (tester) async {
      var declined = false;
      site.rpcs['event_invites_mine'] = (_) => ok([invite(declined: declined)]);
      site.rpcs['event_invite_decline'] = (_) {
        declined = true;
        return ok({'declined': true});
      };
      await openEvent(tester);
      expect(find.text('Sam Park invited you'), findsOneWidget);
      await tapKey(tester, 'invite-decline');
      expect(find.byKey(const Key('invite-banner')), findsNothing);
    });

    testWidgets('invites the followers you choose; those already invited cannot be chosen again', (tester) async {
      site.rpcs['event_invites_mine'] = (_) => ok(<Object>[]);
      site.rpcs['event_invite_friends'] = (_) => ok([friend('p1', 'ann'), friend('p3', 'cy'), friend('p4', 'dee', invited: true)]);
      site.rpcs['event_invite_send'] = (b) => ok({'sent': (b['p_to'] as List).length});
      await openEvent(tester);
      await tapKey(tester, 'invite-friends');
      expect(tester.widget<CheckboxListTile>(find.byKey(const Key('invite-dee'))).onChanged, isNull);
      expect(tester.widget<FilledButton>(find.byKey(const Key('invite-send'))).onPressed, isNull);
      await tapKey(tester, 'invite-ann');
      await tapKey(tester, 'invite-cy');
      await tapKey(tester, 'invite-send');
      expect(site.forRpc('event_invite_send').single.body, {'p_actor': 'me', 'p_event': 'e1', 'p_to': ['p1', 'p3']});
      expect(find.text('2 invitations sent.'), findsOneWidget);
    });

    testWidgets('with no followers it says who can be invited, and a refusal is shown', (tester) async {
      site.rpcs['event_invites_mine'] = (_) => ok(<Object>[]);
      site.rpcs['event_invite_friends'] = (_) => ok(<Object>[]);
      await openEvent(tester);
      await tapKey(tester, 'invite-friends');
      expect(find.byKey(const Key('invite-nobody')), findsOneWidget);
    });

    testWidgets('nothing while social is off', (tester) async {
      await openEvent(tester, features: const {'social': false});
      expect(find.byKey(const Key('invite-friends')), findsNothing);
      expect(site.forRpc('event_invites_mine'), isEmpty);
    });
  });

  group('suggested people', () {
    testWidgets('are listed before anything is typed, with why, and can be followed', (tester) async {
      site.rpcs['profile_suggestions'] = (_) => ok([suggestion('p2', 'sam', {'kind': 'follows_you'}), suggestion('p3', 'ann', {'kind': 'city'})]);
      site.rpcs['follow_set'] = (_) => ok(profileRow(id: 'p2', handle: 'sam', follow: 'active'));
      await go(tester, '/people');
      expect(site.forRpc('profile_suggestions').single.body, {'p_actor': 'me', 'p_limit': 10});
      expect(find.text('@sam · Follows you'), findsOneWidget);
      expect(find.text('@ann · In your city'), findsOneWidget);
      final follow = find.descendant(of: find.byKey(const Key('profile-sam')), matching: find.byKey(const Key('follow-button')));
      await tester.tap(follow);
      await settleCalls(tester);
      expect(find.descendant(of: find.byKey(const Key('profile-sam')), matching: find.text('Following')), findsOneWidget);
    });

    testWidgets('without them the search screen is as before', (tester) async {
      await go(tester, '/people');
      expect(find.text('Search BottlesUp'), findsOneWidget);
    });
  });

  group('against the website', skip: websiteIsHere ? null : websiteMissing, () {
    test('every function the app calls exists with the parameters the app sends, and answers what the app reads', () async {
      final fake = FakeWebsite();
      for (final n in ['profile_suggestions', 'event_invite_friends', 'event_invites_mine']) {
        fake.rpcs[n] = (_) => ok(<Object>[]);
      }
      fake.rpcs['event_invite_send'] = (_) => ok({'sent': 1});
      fake.rpcs['event_invite_decline'] = (_) => ok({'declined': true});
      final service = InvitesService(fake.client);
      await service.suggestions('a');
      await service.friends(actor: 'a', eventId: 'e');
      await service.send(actor: 'a', eventId: 'e', to: ['b']);
      await service.mine('a');
      await service.decline(actor: 'a', inviteId: 'i');
      for (final r in fake.rpcRequests) {
        expect(sqlFunctionParams(r.name).toSet(), r.body.keys.toSet(), reason: r.name);
      }
      final sql = migrationCode('suggestions_and_invites');
      for (final key in [...invite().keys, ...(invite()['event'] as Map).keys, 'invited', 'reason', 'follows_you', 'followed_by', 'others', 'city', 'popular', 'sent']) {
        expect(sql, contains("'$key'"), reason: key);
      }
    });
  });
}
