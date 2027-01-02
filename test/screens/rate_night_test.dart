import 'package:bottles_up_user/features/bookings_site/screens/my_table_bookings_screen.dart';
import 'package:bottles_up_user/features/social/widgets/reviews_widgets.dart';
import 'package:bottles_up_user/features/tickets_site/screens/my_tickets_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_website.dart';
import '../support/pump_site.dart';
import '../support/pump_social.dart';

void main() {
  late FakeWebsite site;

  setUp(() {
    site = FakeWebsite();
    site.rpcs['site_features'] = (_) => ok({'social': true, 'reviews': true});
    site.rpcs['profile_my_profiles'] = (_) => ok([myPersonal()]);
    site.rpcs['review_eligibility'] = (_) => ok({'eligible': true});
  });

  Map<String, dynamic> pastOrder(String id) => orderRow(id: id, eventStart: '2020-01-01T20:00:00Z', eventEnd: '2020-01-02T02:00:00Z');

  Future<void> tickets(WidgetTester tester) async {
    await pumpSite(tester, Scaffold(body: MyTicketsScreen(now: DateTime.utc(2099, 10, 24, 12))), site: site);
    await settleCalls(tester);
  }

  testWidgets('a night you went to offers "Rate your night", for that event; a coming one does not', (tester) async {
    site.tables['site_orders'] = [orderRow(id: 'soon'), pastOrder('past')];
    await tickets(tester);
    expect(find.byKey(const Key('rate-night-e1')), findsOneWidget);
    final asked = site.forRpc('review_eligibility');
    expect(asked.single.body, {'p_actor': 'me', 'p_kind': 'event', 'p_target': 'e1'});
  });

  testWidgets('what you already reviewed says so instead', (tester) async {
    site.rpcs['review_eligibility'] = (_) => ok({'eligible': true, 'mine': 'r1'});
    site.tables['site_orders'] = [pastOrder('past')];
    await tickets(tester);
    expect(find.byKey(const Key('reviewed-e1')), findsOneWidget);
    expect(find.byKey(const Key('rate-night-e1')), findsNothing);
  });

  testWidgets('nothing when the website says you may not review it', (tester) async {
    site.rpcs['review_eligibility'] = (_) => ok({'eligible': false, 'reason': 'x'});
    site.tables['site_orders'] = [pastOrder('past')];
    await tickets(tester);
    expect(find.byKey(const Key('rate-night-e1')), findsNothing);
    expect(find.byKey(const Key('reviewed-e1')), findsNothing);
  });

  testWidgets('while reviews are off nothing is shown and nothing is asked', (tester) async {
    site.rpcs['site_features'] = (_) => ok({'social': true, 'reviews': false});
    site.tables['site_orders'] = [pastOrder('past')];
    await tickets(tester);
    expect(find.byKey(const Key('rate-night-e1')), findsNothing);
    expect(site.forRpc('review_eligibility'), isEmpty);
  });

  testWidgets('a past table night offers it for the venue', (tester) async {
    site.tables['site_table_bookings'] = [bookingRow(id: 'past', date: '2099-10-01')];
    await pumpSite(tester, Scaffold(body: MyTableBookingsScreen(now: DateTime(2099, 11, 1))), site: site);
    await settleCalls(tester);
    expect(find.byKey(const Key('rate-night-v1')), findsOneWidget);
    expect(site.forRpc('review_eligibility').single.body, {'p_actor': 'me', 'p_kind': 'venue', 'p_target': 'v1'});
  });

  testWidgets('only the latest few past nights are asked about', (tester) async {
    site.tables['site_orders'] = [
      for (var i = 0; i < rateNightLimit + 3; i++)
        {...pastOrder('o$i'), 'site_events': {...pastOrder('o$i')['site_events'] as Map, 'id': 'ev$i'}},
    ];
    await tickets(tester);
    expect(site.forRpc('review_eligibility'), hasLength(rateNightLimit));
  });
}
