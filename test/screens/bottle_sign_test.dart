import 'package:bottles_up_user/features/tables/screens/table_booking_screen.dart';
import 'package:bottles_up_user/features/tickets_site/screens/ticket_purchase_screen.dart';
import 'package:bottles_up_user/site/models/venue.dart';
import 'package:bottles_up_user/site/services/venues_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_website.dart';
import '../support/pump_site.dart';
import '../support/website_files.dart';

// A guest can ask for words on a bottle sign when they pre-order a bottle at a club that has signs on. The club's setting decides; the website keeps the words with the booking.
void main() {
  late FakeWebsite site;
  late List<PaymentWaitArgs> started;

  /// [mode] is the club's `sign_mode`; null is a venue row without the column.
  void venue(String? mode) {
    site.tables['site_venues'] = [
      {
        ...venueRow(tables: [tableTypeRow(id: 'tt1', name: 'Booth 1', maxGuests: 6, deposit: 10000)], slots: [slotRow(id: 's1', day: 5, time: '22:00:00')]),
        if (mode != null) 'sign_mode': mode,
      }
    ];
  }

  setUp(() {
    site = FakeWebsite();
    started = [];
    venue('all');
    site.tables['site_bottles'] = [
      {...bottleRow(id: 'b1', price: 25000), 'sign_eligible': false},
      {...bottleRow(id: 'b2', name: 'Don Julio', size: null, price: 40000, sort: 1), 'sign_eligible': true},
    ];
    site.tables['site_content'] = [
      {'bottlesup_fee_bps': 250}
    ];
    site.rpcs['public_venue_refund_policy'] = (b) => (status: 200, body: [{'has_policy': false, 'lines': <String>[]}]);
    site.functions['create-table-booking-checkout'] = (b) => (status: 200, body: {'url': 'https://checkout.stripe.com/c/pay/cs_test_sign'});
  });

  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.ensureVisible(what);
    await tester.tap(what);
    await tester.pumpAndSettle();
  }

  Future<void> toBottles(WidgetTester tester) async {
    await pumpSite(
      tester,
      TableBookingScreen(venueId: 'v1', tableId: 'tt1', dateKey: '2026-10-30', slotId: 's1', now: DateTime(2026, 10, 24), onStarted: (c, a) => started.add(a)),
      site: site,
      account: signedIn,
      opened: [],
    );
    await tap(tester, find.byKey(const Key('to-bottles')));
  }

  Future<void> add(WidgetTester tester, String bottle) => tap(tester, find.byKey(Key('bottle-plus-$bottle')));
  Future<void> remove(WidgetTester tester, String bottle) => tap(tester, find.byKey(Key('bottle-minus-$bottle')));
  final box = find.byKey(const Key('bottle-sign'));

  Future<void> type(WidgetTester tester, String words) async {
    await tester.ensureVisible(box);
    await tester.enterText(box, words);
    await tester.pumpAndSettle();
  }

  Future<Map<String, dynamic>> pay(WidgetTester tester) async {
    await tap(tester, find.byKey(const Key('pay')));
    await settleCalls(tester);
    return site.forFunction('create-table-booking-checkout').single.body;
  }

  String typed(WidgetTester tester) => tester.widget<TextField>(box).controller!.text;

  group('a club with signs for every bottle', () {
    testWidgets('offers the box once a bottle is chosen, shows the words on the review and sends them with the booking', (tester) async {
      await toBottles(tester);
      expect(box, findsNothing);
      await add(tester, 'b1');
      expect(box, findsOneWidget);
      await type(tester, '  Happy 30th Sam  ');
      await tap(tester, find.byKey(const Key('to-review')));
      expect(tester.widget<Text>(find.byKey(const Key('line-sign-value'))).data, 'Happy 30th Sam');
      expect((await pay(tester))['bottle_sign_text'], 'Happy 30th Sam');
      expect(started, hasLength(1));
    });

    testWidgets('sends nothing and shows no line when the box is left blank', (tester) async {
      await toBottles(tester);
      await add(tester, 'b1');
      await type(tester, '    ');
      await tap(tester, find.byKey(const Key('to-review')));
      expect(find.byKey(const Key('line-sign')), findsNothing);
      expect((await pay(tester)).containsKey('bottle_sign_text'), isFalse);
    });

    testWidgets('does not send words once the bottle is taken out again, and keeps them if it is put back', (tester) async {
      await toBottles(tester);
      await add(tester, 'b1');
      await type(tester, 'Cheers');
      await remove(tester, 'b1');
      expect(box, findsNothing);
      await add(tester, 'b1');
      expect(typed(tester), 'Cheers');
      await remove(tester, 'b1');
      await tap(tester, find.byKey(const Key('to-review')));
      expect(find.byKey(const Key('line-sign')), findsNothing);
      expect((await pay(tester)).containsKey('bottle_sign_text'), isFalse);
    });

    testWidgets('takes no more than the website keeps, counts what is typed and never cuts an emoji in half', (tester) async {
      await toBottles(tester);
      await add(tester, 'b1');
      expect(find.text('0/24'), findsOneWidget);
      await type(tester, 'abcdefghij');
      expect(find.text('10/24'), findsOneWidget);
      await type(tester, 'abcdefghijklmnopqrstuvwxyz');
      expect(typed(tester), 'abcdefghijklmnopqrstuvwx');
      expect(find.text('24/24'), findsOneWidget);
      // Full already: typing more changes nothing, even in the middle.
      await type(tester, 'abcZdefghijklmnopqrstuvwx');
      expect(typed(tester), 'abcdefghijklmnopqrstuvwx');
      await type(tester, 'abc');
      // 23 letters and then an emoji, which counts as two: it does not fit.
      await type(tester, '${'a' * 23}\u{1F389}');
      expect(typed(tester), 'a' * 23);
      await type(tester, '${'a' * 22}\u{1F389}');
      expect(typed(tester), '${'a' * 22}\u{1F389}');
    });
  });

  group('a club that picks its sign bottles', () {
    setUp(() => venue('selected'));

    testWidgets('offers the box only with one of those bottles', (tester) async {
      await toBottles(tester);
      await add(tester, 'b1');
      expect(box, findsNothing);
      await add(tester, 'b2');
      expect(box, findsOneWidget);
      await type(tester, 'VIP');
      await remove(tester, 'b2');
      expect(box, findsNothing);
      await tap(tester, find.byKey(const Key('to-review')));
      expect((await pay(tester)).containsKey('bottle_sign_text'), isFalse);
    });

    testWidgets('sends the words when one of those bottles is in the order', (tester) async {
      await toBottles(tester);
      await add(tester, 'b2');
      await type(tester, 'VIP');
      await tap(tester, find.byKey(const Key('to-review')));
      expect((await pay(tester))['bottle_sign_text'], 'VIP');
    });
  });

  for (final (name, mode) in [('with signs off', 'off'), ('that says nothing about signs', null)]) {
    testWidgets('a club $name never offers the box', (tester) async {
      venue(mode);
      await toBottles(tester);
      await add(tester, 'b1');
      await add(tester, 'b2');
      expect(box, findsNothing);
      await tap(tester, find.byKey(const Key('to-review')));
      expect((await pay(tester)).containsKey('bottle_sign_text'), isFalse);
    });
  }

  group('reading the setting', () {
    test('offers nothing when it cannot be read, so the rest of the booking carries on', () async {
      site.failAllWith = 500;
      final offer = await VenuesService(site.client).signOffer('v1');
      expect(offer.coversAny(['b1', 'b2']), isFalse);
    });

    test('asks for this venue and its bottles only', () async {
      venue('selected');
      final offer = await VenuesService(site.client).signOffer('v1');
      expect(offer.bottleIds, {'b2'});
      expect(site.forTable('site_venues').single.query['id'], 'eq.v1');
      expect(site.forTable('site_bottles').single.query['venue_id'], 'eq.v1');
    });
  });

  group('agrees with the website', skip: websiteIsHere ? false : websiteMissing, () {
    test('the checkout takes the words under the same name and keeps the same number of characters', () {
      final source = readFunction('create-table-booking-checkout');
      expect(source, contains('bottle_sign_text.trim().slice(0, $bottleSignMaxLength)'));
      expect(readFunctionFile('_shared/reserveTableBooking.ts'), contains('bottle_sign_text: r.signText'));
    });

    test('the setting and its values are the website\'s', () {
      final sql = migrationCode('bottle_signs');
      expect(sqlWordsAfter(sql, 'sign_mode in'), {'off', 'all', 'selected'});
      expect(columnsOf('site_venues'), contains('sign_mode'));
      expect(columnsOf('site_bottles'), contains('sign_eligible'));
    });
  });
}
