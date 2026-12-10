import 'package:bottles_up_user/features/discover/screens/event_page_screen.dart';
import 'package:bottles_up_user/features/tickets_site/screens/ticket_screen.dart';
import 'package:bottles_up_user/site/models/event_place.dart';
import 'package:bottles_up_user/site/site_config.dart';
import 'package:bottles_up_user/site/when.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_website.dart';
import '../support/pump_site.dart';

// A private venue address on the event page and the ticket: the app shows only what the website hands it.
void main() {
  late FakeWebsite site;

  const address = '48 Hidden Lane';
  const later = '2099-10-23T23:00:00Z';

  void answer(Map<String, dynamic> body, {int status = 200}) => site.rpcs['my_event_location'] = (_) => (status: status, body: body);

  setUp(() {
    site = FakeWebsite();
    site.tables['site_events'] = [{...eventRow(cover: null), 'address': null, 'venue_id': null}];
    final order = orderRow();
    order['site_events'] = {...order['site_events'] as Map, 'address': null};
    site.tables['site_orders'] = [order];
  });

  Future<void> eventPage(WidgetTester tester, {List<Uri>? opened}) async {
    await pumpSite(tester, const EventPageScreen(eventId: 'e1'), site: site, opened: opened);
    await settleCalls(tester);
  }

  Future<void> ticket(WidgetTester tester, {List<Uri>? opened, DateTime? now}) async {
    await pumpSite(tester, TicketScreen(orderId: 'o1', now: now ?? DateTime.utc(2099, 10, 24, 12)), site: site, opened: opened);
    await settleCalls(tester);
  }

  String line(WidgetTester tester) => tester.widget<Text>(find.byKey(const Key('private-address-line'))).data!;

  test('reads the website\'s answer, and anything else as an ordinary event', () {
    final p = parseEventPlace({'private': true, 'has_ticket': true, 'shows_at': later, 'address': ' $address '});
    expect((p.isPrivate, p.hasTicket, p.over, p.address), (true, true, false, address));
    // The same moment, but as the phone's own time, never as UTC (which would read out as the wrong hour anywhere but Greenwich).
    expect(p.showsAt!.isAtSameMomentAs(DateTime.utc(2099, 10, 23, 23)), isTrue);
    expect(p.showsAt!.isUtc, isFalse);
    expect(parseEventPlace({'private': true, 'has_ticket': true, 'shows_at': '2099-10-23T19:00:00-04:00'}).showsAt!.isAtSameMomentAs(DateTime.utc(2099, 10, 23, 23)), isTrue);
    expect(parseEventPlace({'private': false}).isPrivate, isFalse);
    expect(parseEventPlace(null).isPrivate, isFalse);
    expect(parseEventPlace([1]).isPrivate, isFalse);
  });

  testWidgets('someone without a ticket reads that ticket holders get it', (tester) async {
    site.tables['site_orders'] = [];
    answer({'private': true, 'has_ticket': false});
    await eventPage(tester);
    expect(line(tester), 'Ticket holders get the address before the event.');
    expect(find.byKey(const Key('private-directions')), findsNothing);
    expect(site.rpcRequests.where((r) => r.name == 'my_event_location').single.body, {'p_event': 'e1'});
  });

  testWidgets('a ticket holder reads when it will appear, on the ticket', (tester) async {
    answer({'private': true, 'has_ticket': true, 'shows_at': later, 'address': null});
    await ticket(tester);
    expect(find.text('Getting there'), findsOneWidget);
    // 23:00 UTC on 23 Oct, said in the phone's own time (and so 7:00 PM on a Toronto phone), not as the UTC clock reading.
    final local = DateTime.utc(2099, 10, 23, 23).toLocal();
    expect(line(tester), 'The address appears here from ${formatWhen(local)}.');
    expect(find.byKey(const Key('private-directions')), findsNothing);
  });

  testWidgets('and once it is handed over, reads it and gets directions', (tester) async {
    answer({'private': true, 'has_ticket': true, 'shows_at': later, 'address': address});
    final opened = <Uri>[];
    await ticket(tester, opened: opened);
    expect(line(tester), address);
    await tester.ensureVisible(find.byKey(const Key('private-directions')));
    await tester.tap(find.byKey(const Key('private-directions')));
    await tester.pumpAndSettle();
    expect(opened, [mapsSearchUri(address)]);
  });

  testWidgets('the event page shows it to the holder too', (tester) async {
    answer({'private': true, 'has_ticket': true, 'shows_at': later, 'address': address});
    await eventPage(tester);
    expect(line(tester), address);
  });

  testWidgets('nothing is added for an ordinary event, one that is over, or a website that cannot answer', (tester) async {
    for (final (body, status) in [
      ({'private': false}, 200),
      ({'private': true, 'has_ticket': true, 'over': true}, 200),
      ({'message': 'no such function'}, 404),
    ]) {
      answer(body, status: status);
      await ticket(tester);
      expect(find.byKey(const Key('private-address')), findsNothing, reason: '$body');
      expect(find.byKey(const Key('ticket-qr')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('an event with a public address is never asked about', (tester) async {
    site.tables['site_events'] = [eventRow(cover: null)];
    site.tables['site_orders'] = [orderRow()];
    await eventPage(tester);
    await ticket(tester);
    expect(site.rpcRequests.where((r) => r.name == 'my_event_location'), isEmpty);
  });

  testWidgets('a refunded or past ticket asks nothing', (tester) async {
    answer({'private': true, 'has_ticket': true, 'address': address});
    await ticket(tester, now: DateTime.utc(2100));
    expect(find.byKey(const Key('private-address')), findsNothing);
    final order = orderRow(status: 'refunded');
    order['site_events'] = {...order['site_events'] as Map, 'address': null};
    site.tables['site_orders'] = [order];
    await tester.pumpWidget(const SizedBox());
    await ticket(tester);
    expect(find.byKey(const Key('private-address')), findsNothing);
    expect(site.rpcRequests.where((r) => r.name == 'my_event_location'), isEmpty);
  });
}
