import 'package:bottles_up_user/features/discover/screens/event_page_screen.dart';
import 'package:bottles_up_user/features/discover/widgets/event_content.dart';
import 'package:bottles_up_user/shared/widgets/site_widgets.dart';
import 'package:bottles_up_user/site/providers/site_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/fake_website.dart';
import '../support/pump_site.dart';
import '../support/pump_social.dart';

// "Your night", house rules, more photos, the organizer, "Who's going" and the setting that takes a person off guest lists.

void main() {
  late FakeWebsite site;

  Map<String, dynamic> row({Map<String, dynamic> more = const {}}) => {...eventRow(cover: null, tiers: [tierRow()]), ...more};

  setUp(() {
    site = FakeWebsite();
    site.tables['site_events'] = [row()];
    site.tables['site_orders'] = [];
    // A plain box stands in for a downloaded picture, carrying its address.
    NetworkPicture.imageOverride = (url, fit, width, height) => SizedBox(key: ValueKey('img:$url'), width: width, height: height ?? 300);
    addTearDown(() => NetworkPicture.imageOverride = null);
  });

  Future<void> openPlain(WidgetTester tester) => pumpSite(tester, const EventPageScreen(eventId: 'e1'), site: site);
  double topOf(WidgetTester tester, Finder f) => tester.getTopLeft(f).dy;

  group('what the organizer wrote', () {
    testWidgets('the night is shown in the order given, past midnight, in ordinary times', (tester) async {
      site.tables['site_events'] = [
        row(more: {
          'itinerary': [
            {'time': '22:00', 'title': 'Doors open'},
            {'time': '00:30', 'title': 'Headliner'},
            {'time': 'soon', 'title': 'Odd one'},
            {'time': '01:00'},
          ],
        }),
      ];
      await openPlain(tester);
      expect(find.text('Your night'), findsOneWidget);
      expect(find.text('10:00 PM'), findsOneWidget);
      expect(find.text('12:30 AM'), findsOneWidget);
      expect(find.text('soon'), findsOneWidget);
      expect(topOf(tester, find.text('Doors open')), lessThan(topOf(tester, find.text('Headliner'))));
      // A line with nothing to say is left out.
      expect(find.text('1:00 AM'), findsNothing);
      // It comes after the tickets.
      expect(topOf(tester, find.byKey(const Key('tier-t1'))), lessThan(topOf(tester, find.byKey(const Key('event-night')))));
    });

    testWidgets('house rules sit under what to know', (tester) async {
      site.tables['site_events'] = [
        row(more: {'house_rules': ['No re-entry', '  ']}),
      ];
      await openPlain(tester);
      expect(find.text('House rules'), findsOneWidget);
      expect(find.text('No re-entry'), findsOneWidget);
      expect(topOf(tester, find.text('19+')), lessThan(topOf(tester, find.text('House rules'))));
    });

    testWidgets('a database without these columns leaves them off, and the event still loads', (tester) async {
      site.tables['site_events'] = [
        row(more: {'house_rules': ['No re-entry'], 'itinerary': [{'time': '22:00', 'title': 'Doors'}]}),
      ];
      site.missingColumns['site_events'] = {'house_rules', 'itinerary'};
      await openPlain(tester);
      expect(find.byKey(const Key('event-title')), findsOneWidget);
      expect(find.byKey(const Key('event-night')), findsNothing);
      expect(find.text('House rules'), findsNothing);
      expect(find.byKey(const Key('event-photos')), findsNothing);
    });

    testWidgets('more photos are swiped through, with a dot for each; a picture is not shown twice', (tester) async {
      site.tables['site_events'] = [
        row(more: {'cover_image_url': 'https://img.example/a.jpg', 'gallery': ['https://img.example/a.jpg', 'https://img.example/b.jpg']}),
      ];
      await openPlain(tester);
      expect(find.byKey(const Key('event-photos')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('event-photo-dots')), matching: find.byType(Container)), findsNWidgets(2));
      expect(find.byKey(const ValueKey('img:https://img.example/a.jpg')), findsOneWidget);
      await tester.drag(find.byKey(const Key('event-photos')), const Offset(-900, 0));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('img:https://img.example/b.jpg')), findsOneWidget);
    });

    testWidgets('the organizer gets a card when there is something to say about them', (tester) async {
      await openPlain(tester);
      expect(find.byKey(const Key('event-organizer')), findsNothing);
      site.tables['site_events'] = [
        row(more: {'organizer_bio': 'Putting on nights since 2019.'}),
      ];
      await tester.pumpWidget(const SizedBox());
      await openPlain(tester);
      expect(find.byKey(const Key('event-organizer')), findsOneWidget);
      expect(find.text('Putting on nights since 2019.'), findsOneWidget);
      expect(find.byKey(const Key('organizer-profile')), findsNothing);
    });
  });

  group('with the social side on', () {
    const on = {'social': true};
    String path(GoRouter r) => r.routerDelegate.currentConfiguration.last.matchedLocation;
    Map<String, dynamic> person(String id, String handle, String name) => profileRow(id: id, handle: handle, name: name);

    setUp(() {
      site.tables['site_orders'] = [orderRow()];
      site.rpcs['event_guest_list'] = (_) => ok({'available': true, 'count': 2, 'people': [person('p-sam', 'sam', 'Sam Roe'), person('p-kim', 'kim', 'Kim Poe')]});
      site.rpcs['event_organizer_profile'] = (_) => ok(profileRow(id: 'org', kind: 'business', handle: 'nightco', name: 'Night Co', category: 'event_group'));
    });

    testWidgets("a ticket holder sees who's going, asked as their own profile", (tester) async {
      await openSocial(tester, site, '/events/e1', features: on);
      expect(find.text("Who's going"), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const Key('whos-going-count'))).data, '2 people');
      expect(site.forRpc('event_guest_list').single.body, {'p_actor': 'me', 'p_event': 'e1'});
      await tester.ensureVisible(find.byKey(const Key('whos-going-all')));
      await tester.tap(find.byKey(const Key('whos-going-all')));
      await tester.pumpAndSettle();
      expect(find.text('Sam Roe'), findsOneWidget);
      expect(find.text('Kim Poe'), findsOneWidget);
    });

    testWidgets('someone not on the list is told so, with the way to turn it on', (tester) async {
      site.rpcs['guest_list_privacy'] = (_) => ok({'show': false});
      site.rpcs['notification_prefs'] = (_) => ok(<String, bool>{});
      final router = await openSocial(tester, site, '/events/e1', features: on);
      expect(find.text("You're not on this list. Turn it on in Privacy."), findsOneWidget);
      expect(find.text('Other ticket holders may see you here.'), findsNothing);
      await tester.ensureVisible(find.byKey(const Key('whos-going-privacy')));
      await tester.tap(find.byKey(const Key('whos-going-privacy')));
      await tester.pumpAndSettle();
      expect(path(router), '/me/settings');
    });

    testWidgets('someone who turned it on is told others may see them', (tester) async {
      site.rpcs['guest_list_privacy'] = (_) => ok({'show': true});
      await openSocial(tester, site, '/events/e1', features: on);
      expect(find.text('Other ticket holders may see you here.'), findsOneWidget);
    });

    testWidgets('when their setting cannot be read, nothing is claimed either way', (tester) async {
      await openSocial(tester, site, '/events/e1', features: on);
      expect(tester.widget<Text>(find.byKey(const Key('whos-going-me'))).data, '');
      expect(find.byKey(const Key('whos-going-privacy')), findsOneWidget);
    });

    testWidgets('someone with no ticket is not shown it, and the website is not asked', (tester) async {
      site.tables['site_orders'] = [];
      await openSocial(tester, site, '/events/e1', features: on);
      expect(find.byKey(const Key('whos-going')), findsNothing);
      expect(site.forRpc('event_guest_list'), isEmpty);
    });

    testWidgets('closed by the website means nothing is shown', (tester) async {
      site.rpcs['event_guest_list'] = (_) => ok({'available': false});
      await openSocial(tester, site, '/events/e1', features: on);
      expect(find.byKey(const Key('whos-going')), findsNothing);
      expect(find.byKey(const Key('event-going')), findsOneWidget);
    });

    testWidgets('a failure leaves the page as it was', (tester) async {
      site.rpcs.remove('event_guest_list');
      site.rpcs.remove('event_organizer_profile');
      await openSocial(tester, site, '/events/e1', features: on);
      expect(find.byKey(const Key('whos-going')), findsNothing);
      expect(find.byKey(const Key('event-title')), findsOneWidget);
    });

    testWidgets('an empty list says so', (tester) async {
      site.rpcs['event_guest_list'] = (_) => ok({'available': true, 'count': 0, 'people': <Object>[]});
      await openSocial(tester, site, '/events/e1', features: on);
      expect(find.text('No one else is showing yet.'), findsOneWidget);
    });

    testWidgets("the organizer's profile is one tap away", (tester) async {
      site.rpcs['profile_get'] = (_) => ok(profileRow(id: 'org', kind: 'business', handle: 'nightco', name: 'Night Co'));
      final router = await openSocial(tester, site, '/events/e1', features: on);
      await tester.ensureVisible(find.byKey(const Key('organizer-profile')));
      await tester.tap(find.byKey(const Key('organizer-profile')));
      await tester.pumpAndSettle();
      expect(path(router), '/u/nightco');
    });

    testWidgets('with the social side off, neither is asked for or shown', (tester) async {
      await openSocial(tester, site, '/events/e1', features: const {'social': false});
      expect(find.byKey(const Key('whos-going')), findsNothing);
      expect(find.byKey(const Key('organizer-profile')), findsNothing);
      expect(site.forRpc('event_guest_list'), isEmpty);
      expect(site.forRpc('event_organizer_profile'), isEmpty);
    });
  });

  group('show me on guest lists', () {
    const on = {'social': true};
    late bool shown;

    setUp(() {
      shown = false;
      site.rpcs['notification_prefs'] = (_) => ok(<String, bool>{});
      site.rpcs['guest_list_privacy'] = (_) => ok({'show': shown});
      site.rpcs['guest_list_privacy_set'] = (b) {
        shown = b['p_show'] as bool;
        return ok({'show': shown});
      };
    });

    bool value(WidgetTester tester) => tester.widget<SwitchListTile>(find.byKey(const Key('guest-lists'))).value;

    testWidgets('is off until the person turns it on', (tester) async {
      await openSocial(tester, site, '/me/settings', features: on);
      expect(value(tester), isFalse);
      await tester.tap(find.byKey(const Key('guest-lists')));
      await tester.pumpAndSettle();
      expect(site.forRpc('guest_list_privacy_set').single.body, {'p_actor': 'me', 'p_show': true});
      expect(value(tester), isTrue);
    });

    testWidgets('a refusal is shown and the switch stays as it was', (tester) async {
      site.rpcs['guest_list_privacy_set'] = (_) => raised('Choose on or off.');
      await openSocial(tester, site, '/me/settings', features: on);
      await tester.tap(find.byKey(const Key('guest-lists')));
      await tester.pumpAndSettle();
      expect(find.text('Choose on or off.'), findsOneWidget);
      expect(value(tester), isFalse);
    });

    testWidgets('an answer that cannot be read shows no switch to mislead', (tester) async {
      site.rpcs['guest_list_privacy'] = (_) => ok({'show': 'maybe'});
      await openSocial(tester, site, '/me/settings', features: on);
      expect(find.byKey(const Key('guest-lists')), findsNothing);
      expect(find.byKey(const Key('guest-lists-failed')), findsOneWidget);
    });

    testWidgets('a business profile has no such setting', (tester) async {
      await openSocial(tester, site, '/me/settings', features: on, mine: [myPersonal(), myBusiness()], overrides: [selectedProfileIdProvider.overrideWith((ref) => 'biz')]);
      expect(find.text('Show me on guest lists'), findsNothing);
      expect(site.forRpc('guest_list_privacy'), isEmpty);
    });
  });

  test('times read as the rest of the app writes them', () {
    expect(nightTime('00:05'), '12:05 AM');
    expect(nightTime('12:00'), '12:00 PM');
    expect(nightTime('9'), '9');
  });
}
