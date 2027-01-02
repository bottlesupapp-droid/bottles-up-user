import 'package:bottles_up_user/features/discover/screens/events_screen.dart';
import 'package:bottles_up_user/site/models/site_event.dart';
import 'package:bottles_up_user/site/rules/event_rules.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_website.dart';
import '../support/pump_site.dart';

void main() {
  late FakeWebsite site;

  setUp(() {
    site = FakeWebsite();
    site.rpcs['site_features'] = (_) => ok({'social': true});
    site.rpcs['profile_my_profiles'] = (_) => ok([profileRow(id: 'me', handle: 'dana', mine: true, interests: const ['brunch', 'rooftop'])]);
    site.tables['site_events'] = [
      eventRow(id: 'e1', title: 'Friday Night', cover: null, venue: 'Club A', start: '2099-10-24T23:00:00Z'),
      eventRow(id: 'e2', title: 'Sunday Brunch', cover: null, category: 'Day party', venue: 'Rooftop', start: '2099-10-26T16:00:00Z'),
    ];
  });

  Future<void> open(WidgetTester tester, {bool adult = true}) async {
    await pumpSite(tester, const Scaffold(body: EventsScreen()), site: site, adult: adult);
    await settleCalls(tester);
  }

  testWidgets('"My interests" narrows the list to what you like, says why, and comes off again', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const Key('my-interests')));
    await tester.pump();
    expect(find.byKey(const Key('event-e2')), findsOneWidget);
    expect(find.byKey(const Key('event-e1')), findsNothing);
    expect(tester.widget<Text>(find.byKey(const Key('interests-line'))).data, 'Picked from your interests: brunch, rooftop.');
    await tester.tap(find.byKey(const Key('my-interests')));
    await tester.pump();
    expect(find.byKey(const Key('event-e1')), findsOneWidget);
    expect(find.byKey(const Key('interests-line')), findsNothing);
  });

  testWidgets('nothing matching says so', (tester) async {
    site.rpcs['profile_my_profiles'] = (_) => ok([profileRow(id: 'me', handle: 'dana', mine: true, interests: const ['opera'])]);
    await open(tester);
    await tester.tap(find.byKey(const Key('my-interests')));
    await tester.pump();
    expect(find.text('Nothing matches your interests'), findsOneWidget);
  });

  testWidgets('no chip without interests, or while social is off', (tester) async {
    site.rpcs['profile_my_profiles'] = (_) => ok([profileRow(id: 'me', handle: 'dana', mine: true)]);
    await open(tester);
    expect(find.byKey(const Key('my-interests')), findsNothing);
  });

  testWidgets('social off: no chip and the profile is not asked for', (tester) async {
    site.rpcs['site_features'] = (_) => ok({'social': false});
    await open(tester);
    expect(find.byKey(const Key('my-interests')), findsNothing);
    expect(site.forRpc('profile_my_profiles'), isEmpty);
  });

  group('matching an event to interests', () {
    SiteEvent event({String? title, String? category, String description = '', List<Object> lineup = const []}) =>
        parseSiteEvent(eventRow(title: title ?? 'A night', category: category, description: description, lineup: lineup))!;

    test('whole words only, whatever the capitals', () {
      expect(matchesInterests(event(title: 'AFROBEATS Fridays'), const ['afrobeats']), isTrue);
      expect(matchesInterests(event(title: 'Brunchfest'), const ['brunch']), isFalse);
      expect(matchesInterests(event(title: 'The art show'), const ['art']), isTrue);
      expect(matchesInterests(event(title: 'The party'), const ['art']), isFalse);
    });

    test('looks at the category, the description and who is playing', () {
      expect(matchesInterests(event(category: 'Rooftop'), const ['rooftop']), isTrue);
      expect(matchesInterests(event(description: 'Amapiano all night.'), const ['amapiano']), isTrue);
      expect(matchesInterests(event(lineup: const ['DJ Kemet']), const ['kemet']), isTrue);
    });

    test('an interest with symbols is taken as written', () {
      expect(matchesInterests(event(title: 'R&B night'), const ['r&b']), isTrue);
      expect(matchesInterests(event(title: 'Rob night'), const ['r.b']), isFalse);
    });

    test('no interests match nothing', () {
      expect(matchesInterests(event(title: 'Anything'), const []), isFalse);
    });
  });
}
