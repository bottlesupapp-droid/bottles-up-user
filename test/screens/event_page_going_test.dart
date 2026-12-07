import 'package:bottles_up_user/features/discover/screens/event_page_screen.dart';
import 'package:bottles_up_user/site/models/ticket_order.dart';
import 'package:bottles_up_user/site/providers/site_providers.dart';
import 'package:bottles_up_user/site/site_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_website.dart';
import '../support/pump_site.dart';

// The event page's order (tickets before the long text), "You're going" for someone who already has a ticket, and Directions.

String textOf(WidgetTester tester, String key) => tester.widget<Text>(find.byKey(Key(key))).data!;

double topOf(WidgetTester tester, Finder finder) => tester.getTopLeft(finder).dy;

void main() {
  late FakeWebsite site;

  setUp(() {
    site = FakeWebsite();
    site.tables['site_events'] = [eventRow(cover: null)];
    site.tables['site_orders'] = [];
  });

  Future<void> open(WidgetTester tester, {void Function(BuildContext, TicketOrder)? onShowTicket, List<Uri>? opened}) =>
      pumpSite(tester, EventPageScreen(eventId: 'e1', onShowTicket: onShowTicket), site: site, opened: opened);

  testWidgets('the tickets come before the description, the line-up and what to know', (tester) async {
    await open(tester);
    final tickets = topOf(tester, find.byKey(const Key('tier-t1')));
    expect(topOf(tester, find.byKey(const Key('event-when'))), lessThan(tickets));
    expect(tickets, lessThan(topOf(tester, find.byKey(const Key('event-description')))));
    expect(tickets, lessThan(topOf(tester, find.byKey(const Key('lineup-DJ One')))));
    expect(tickets, lessThan(topOf(tester, find.text('19+'))));
  });

  testWidgets('someone with a ticket is told they are going, with what they hold and its code, and can open it', (tester) async {
    site.tables['site_orders'] = [orderRow()];
    TicketOrder? shown;
    await open(tester, onShowTicket: (c, o) => shown = o);

    expect(find.text('You\'re going'), findsOneWidget);
    expect(textOf(tester, 'going-what-o1'), 'General × 2');
    expect(textOf(tester, 'going-code-o1'), 'BU-ABCD2345');
    expect(topOf(tester, find.byKey(const Key('event-going'))), lessThan(topOf(tester, find.byKey(const Key('tier-t1')))));
    // More can still be bought.
    expect(find.byKey(const Key('get-tickets')), findsOneWidget);

    await tester.tap(find.byKey(const Key('going-show-o1')));
    expect(shown?.id, 'o1');
  });

  testWidgets('each order for the event has its own line, and a used one says so', (tester) async {
    site.tables['site_orders'] = [orderRow(), orderRow(id: 'o2', quantity: 1, code: 'BU-WXYZ6789', checkedIn: '2099-10-24T23:30:00Z')];
    final shown = <String>[];
    await open(tester, onShowTicket: (c, o) => shown.add(o.id));
    expect(textOf(tester, 'going-what-o2'), 'General × 1');
    expect(textOf(tester, 'going-code-o2'), 'BU-WXYZ6789 · checked in');
    expect(textOf(tester, 'going-code-o1'), 'BU-ABCD2345');
    await tester.tap(find.byKey(const Key('going-show-o1')));
    await tester.tap(find.byKey(const Key('going-show-o2')));
    expect(shown, ['o1', 'o2'], reason: 'each button opens its own ticket');
  });

  for (final (name, row) in [
    ('no order at all', null),
    ('a refunded order', orderRow(status: 'refunded')),
    ('an order that was never paid', orderRow(status: 'pending', code: null)),
    ('a paid order that has no code yet', orderRow(code: null)),
    ('a ticket for another event', {...orderRow(), 'site_events': {'id': 'e2', 'title': 'Another night'}}),
  ]) {
    testWidgets('$name does not say you are going', (tester) async {
      site.tables['site_orders'] = [if (row != null) row];
      await open(tester);
      expect(find.byKey(const Key('event-page')), findsOneWidget);
      expect(find.byKey(const Key('event-going')), findsNothing);
    });
  }

  testWidgets('an event that is over does not say you are going', (tester) async {
    site.tables['site_events'] = [eventRow(cover: null, start: '2020-01-01T20:00:00Z', end: '2020-01-02T02:00:00Z')];
    site.tables['site_orders'] = [orderRow()];
    await open(tester);
    expect(find.byKey(const Key('event-over')), findsOneWidget);
    expect(find.byKey(const Key('event-going')), findsNothing);
  });

  testWidgets('if the person\'s tickets cannot be loaded the event still shows', (tester) async {
    await pumpSite(tester, const EventPageScreen(eventId: 'e1'), site: site, overrides: [myTicketOrdersProvider.overrideWith((ref) async => throw Exception('offline'))]);
    expect(find.byKey(const Key('tier-t1')), findsOneWidget);
    expect(find.byKey(const Key('event-going')), findsNothing);
    expect(find.byKey(const Key('load-failed-message')), findsNothing);
  });

  testWidgets('Directions opens a map search for the event\'s address', (tester) async {
    final opened = <Uri>[];
    await open(tester, opened: opened);
    await tester.tap(find.byKey(const Key('event-directions')));
    await tester.pump();
    expect(opened, [mapsSearchUri('1 King St W, Toronto')]);
  });

  testWidgets('an event with no address offers no directions', (tester) async {
    site.tables['site_events'] = [{...eventRow(cover: null), 'address': null}];
    await open(tester);
    expect(find.byKey(const Key('event-when')), findsOneWidget);
    expect(find.byKey(const Key('event-directions')), findsNothing);
  });
}
