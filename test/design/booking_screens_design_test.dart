import 'package:bottles_up_user/core/theme/app_tokens.dart';
import 'package:bottles_up_user/core/ui/bu_kit.dart';
import 'package:bottles_up_user/features/bookings_site/screens/bookings_tab.dart';
import 'package:bottles_up_user/features/bookings_site/screens/my_table_bookings_screen.dart';
import 'package:bottles_up_user/features/bookings_site/screens/table_booking_detail_screen.dart';
import 'package:bottles_up_user/features/discover/screens/event_page_screen.dart';
import 'package:bottles_up_user/features/discover/screens/events_screen.dart';
import 'package:bottles_up_user/features/tables/screens/tables_screen.dart';
import 'package:bottles_up_user/features/tables/screens/venue_screen.dart';
import 'package:bottles_up_user/features/tickets_site/screens/my_tickets_screen.dart';
import 'package:bottles_up_user/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_website.dart';
import '../support/pump_site.dart';

// The booking side (events, tables, bookings, tickets) in the prototype's look: an eyebrow over each tab's title, section headings from the kit, status
// words as pills in the design's tones, the selected ticket washed in orange. The keys, sentences and behaviour are the ones the older tests pin.
const t = BuTokens.dark;

Future<void> show(WidgetTester tester, Widget child, FakeWebsite site, {bool settle = true}) => pumpSite(tester, child, site: site, theme: AppTheme.darkTheme, settle: settle);

Color pillColor(WidgetTester tester, String key) => tester.widget<Text>(find.descendant(of: find.byKey(Key(key)), matching: find.byType(Text))).style!.color!;

void main() {
  late FakeWebsite site;
  setUp(() => site = FakeWebsite());

  group('the three tabs lead with an eyebrow and a 29-point title', () {
    testWidgets('Events', (tester) async {
      site.tables['site_events'] = [eventRow(cover: null)];
      await show(tester, const Scaffold(body: EventsScreen()), site);
      expect(find.text('DISCOVER'), findsOneWidget);
      expect(tester.widget<Text>(find.text('Events')).style!.fontSize, 29);
      expect(find.byType(BuPageHeader), findsOneWidget);
      expect(tester.widget<TextField>(find.byKey(const Key('events-search'))).decoration!.border, isNull, reason: 'the theme draws the field');
    });

    testWidgets('VIP tables', (tester) async {
      site.tables['site_venues'] = [venueRow()];
      await show(tester, const Scaffold(body: TablesScreen()), site);
      expect(find.text('RESERVE'), findsOneWidget);
      expect(find.text('VIP tables'), findsOneWidget);
      expect(find.text('Reserve a table, add bottles, skip the line.'), findsOneWidget);
      expect(tester.widget<TextField>(find.byKey(const Key('tables-search'))).decoration!.border, isNull);
    });

    testWidgets('Bookings', (tester) async {
      await show(tester, Scaffold(body: BookingsTab(now: DateTime(2099, 11, 1))), site);
      expect(find.text('YOURS'), findsOneWidget);
      expect(tester.widget<Text>(find.text('Bookings')).style!.fontSize, 29);
    });

    testWidgets('Bookings with its own title elsewhere has no second heading', (tester) async {
      await show(tester, Scaffold(body: BookingsTab(now: DateTime(2099, 11, 1), showTitle: false)), site);
      expect(find.byType(BuPageHeader), findsNothing);
    });
  });

  group('status words are pills in the design\'s tones', () {
    testWidgets('tickets: Ended and Used are quiet, Refunded asks for a look', (tester) async {
      site.tables['site_orders'] = [
        orderRow(id: 'past', eventStart: '2099-10-01T23:00:00Z', eventEnd: '2099-10-02T05:00:00Z'),
        orderRow(id: 'used', checkedIn: '2099-10-24T23:30:00Z'),
        orderRow(id: 'refunded', status: 'refunded'),
      ];
      await show(tester, Scaffold(body: MyTicketsScreen(now: DateTime.utc(2099, 10, 24, 12))), site);
      expect(find.byType(BuStatusPill), findsNWidgets(3));
      expect(pillColor(tester, 'order-chip-past'), t.muted);
      expect(pillColor(tester, 'order-chip-used'), t.muted);
      expect(pillColor(tester, 'order-chip-refunded'), t.amber);
    });

    testWidgets('tables: Checked in is green, Cancelled red, Refunded amber, Ended quiet', (tester) async {
      site.tables['site_table_bookings'] = [
        bookingRow(id: 'past', date: '2099-10-01'),
        bookingRow(id: 'here', date: '2099-11-01', time: '23:00:00', checkedIn: '2099-11-01T23:30:00Z'),
        bookingRow(id: 'cancelled', status: 'cancelled', code: null, date: '2099-11-20'),
        bookingRow(id: 'refunded', status: 'refunded', date: '2099-11-21'),
      ];
      await show(tester, Scaffold(body: MyTableBookingsScreen(now: DateTime(2099, 11, 1))), site);
      expect(pillColor(tester, 'booking-chip-past'), t.muted);
      expect(pillColor(tester, 'booking-chip-here'), t.green);
      expect(pillColor(tester, 'booking-chip-cancelled'), t.red);
      expect(pillColor(tester, 'booking-chip-refunded'), t.amber);
    });

    testWidgets('the groups under the list are kit section headings', (tester) async {
      site.tables['site_table_bookings'] = [bookingRow(id: 'past', date: '2099-10-01'), bookingRow(id: 'later', date: '2099-12-01')];
      await show(tester, Scaffold(body: MyTableBookingsScreen(now: DateTime(2099, 11, 1))), site);
      expect(find.widgetWithText(BuSectionHeader, 'Past'), findsOneWidget);
    });

    testWidgets('a booking\'s page: Confirmed is green, a bottle line says Paid in green and its service state as a quiet pill', (tester) async {
      site.tables['site_table_bookings'] = [bookingRow()];
      for (final tb in ['site_table_booking_club_payments', 'site_table_booking_refunds', 'site_table_booking_bottle_substitutions']) {
        site.tables[tb] = [];
      }
      site.tables['site_table_booking_bottles'] = [bottleLineRow()];
      site.rpcs['public_venue_refund_policy'] = (b) => (status: 200, body: <Object>[]);
      site.functions['manage-guest-tickets'] = (b) => (status: 200, body: {'guests': <Object>[]});
      await show(tester, TableBookingDetailScreen(bookingId: 'bk1', now: DateTime(2099, 11, 1)), site, settle: false);
      await settleCalls(tester);
      expect(pillColor(tester, 'bd-status'), t.green);
      expect(pillColor(tester, 'bottle-pay-l1'), t.green);
    });
  });

  group('the event page', () {
    setUp(() {
      site.tables['site_events'] = [
        eventRow(cover: null, tiers: [
          tierRow(id: 't1', name: 'General', price: 5000, capacity: 100, sold: 20),
          tierRow(id: 't2', name: 'VIP entry', price: 12000, capacity: 20, sold: 17),
        ]),
      ];
    });

    testWidgets('the category is the eyebrow, the title the 24-point heading, the sections kit headings', (tester) async {
      await show(tester, const EventPageScreen(eventId: 'e1'), site);
      expect(find.widgetWithText(BuEyebrow, 'NIGHTLIFE'), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const Key('event-title'))).style!.fontSize, 24);
      expect(tester.widget<Text>(find.byKey(const Key('event-title'))).style!.fontWeight, FontWeight.w800);
      for (final title in ['Line-up', 'Good to know', 'Tickets']) {
        expect(find.widgetWithText(BuSectionHeader, title), findsOneWidget, reason: title);
      }
      expect(find.text('ON SALE'), findsOneWidget);
    });

    testWidgets('the ticket you choose is washed in orange with an orange edge; the others are plain outlined cards', (tester) async {
      await show(tester, const EventPageScreen(eventId: 'e1'), site);
      Card card(String id) => tester.widget<Card>(find.byKey(Key('tier-$id')));
      expect((card('t1').shape! as RoundedRectangleBorder).side.color, t.hairline);
      expect(card('t1').color, isNull);
      await tester.tap(find.byKey(const Key('tier-t1')));
      await tester.pump();
      expect(card('t1').color, t.orangeWash);
      expect((card('t1').shape! as RoundedRectangleBorder).side.color, t.orange);
      expect((card('t2').shape! as RoundedRectangleBorder).side.color, t.hairline);
      expect(find.byKey(const Key('tier-selected')), findsOneWidget);
    });
  });

  testWidgets('a venue\'s page: the category is the eyebrow, the name the heading, the sections kit headings, a table\'s badge a pill', (tester) async {
    site.tables['site_venues'] = [
      venueRow(tables: [{...tableTypeRow(id: 'tt1', name: 'Booth 1'), 'badge_label': 'Popular'}], slots: [slotRow(id: 'early', day: 5, time: '21:00:00')]),
    ];
    site.rpcs['get_unavailable_table_types'] = (b) => (status: 200, body: <Object>[]);
    await show(tester, VenueScreen(venueId: 'v1', initialNight: '2099-11-06', now: DateTime(2099, 11, 1)), site);
    expect(find.byType(BuEyebrow), findsWidgets);
    expect(tester.widget<Text>(find.byKey(const Key('venue-title'))).style!.fontSize, 24);
    expect(find.widgetWithText(BuSectionHeader, 'Pick a date and time'), findsOneWidget);
    expect(find.widgetWithText(BuSectionHeader, 'Tables'), findsOneWidget);
    expect(find.widgetWithText(BuStatusPill, 'Popular'), findsOneWidget);
  });
}
