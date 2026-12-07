import 'package:bottles_up_user/features/auth/widgets/add_email_panel.dart';
import 'package:bottles_up_user/features/bookings_site/screens/my_bookings_screen.dart';
import 'package:bottles_up_user/features/tables/screens/table_booking_screen.dart';
import 'package:bottles_up_user/features/tickets_site/screens/ticket_purchase_screen.dart';
import 'package:bottles_up_user/site/providers/site_providers.dart';
import 'package:bottles_up_user/site/services/account_email_service.dart';
import 'package:bottles_up_user/site/site_error.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_website.dart';
import '../support/pump_site.dart';

// A person who signed in with a phone number has no e-mail address, and the app buys and finds bookings by it. They are asked for one, not told to "sign in".

void main() {
  late FakeWebsite site;

  setUp(() async {
    site = FakeWebsite();
    await site.signIn(id: 'u1', email: null);
    site.tables['profiles'] = [];
    site.tables['site_orders'] = [];
    site.tables['site_table_bookings'] = [];
  });

  /// The screen with the app's real idea of who is signed in (not the stand-in account the other screen tests use).
  Future<void> show(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(800, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(overrides: [siteClientProvider.overrideWithValue(site.client)], child: MaterialApp(home: child)));
    await settleCalls(tester);
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(Key(key)));
    await settleCalls(tester);
  }

  String textOf(WidgetTester tester, String key) => tester.widget<Text>(find.byKey(Key(key))).data!;

  group('the service', () {
    test('asks for a link to the address, which stays unconfirmed until it is opened', () async {
      final service = AccountEmailService(site.client);
      expect(service.waitingFor, isNull);
      await service.request('  dana@example.com ');
      expect(site.accountUpdates.single, {'email': 'dana@example.com'});
      expect(service.waitingFor, 'dana@example.com');
      expect(await service.confirmed(), isFalse);
      site.openEmailLink();
      expect(await service.confirmed(), isTrue);
      expect(site.client.auth.currentUser?.email, 'dana@example.com');
      expect(site.sessionRefreshes, 2, reason: 'a new token each time: the database reads the address from it');
    });

    test('says in plain words why a link could not be sent', () async {
      final service = AccountEmailService(site.client);
      Future<void> expectSentence(String sentence) => expectLater(service.request('a@b.co'), throwsA(isA<SiteException>().having((e) => e.message, 'message', sentence)));

      site.accountUpdateError = (status: 422, body: {'code': 422, 'error_code': 'email_exists', 'msg': 'A user with this email address has already been registered'});
      await expectSentence('That e-mail already has a BottlesUp account. Use another address, or sign out and sign in with that one.');
      site.accountUpdateError = (status: 429, body: {'code': 429, 'error_code': 'over_email_send_rate_limit', 'msg': 'rate limit'});
      await expectSentence('Please wait a minute before asking for another e-mail.');
      site.accountUpdateError = (status: 500, body: {'msg': 'boom'});
      await expectSentence('We could not send the e-mail. Check your connection and try again.');
    });
  });

  group('the panel', () {
    const panel = Scaffold(body: AddEmailPanel(why: 'Because.'));

    testWidgets('suggests the address from the profile, so it is not typed twice', (tester) async {
      site.tables['profiles'] = [
        {'name': 'Dana', 'email': 'dana@example.com', 'phone_number': '+14165550100', 'date_of_birth': '1990-01-01'}
      ];
      await show(tester, panel);
      expect(tester.widget<TextField>(find.byKey(const Key('add-email-field'))).controller!.text, 'dana@example.com');
    });

    testWidgets('does not send something that is not an address', (tester) async {
      await show(tester, panel);
      await tester.enterText(find.byKey(const Key('add-email-field')), 'dana');
      await tap(tester, 'add-email-send');
      expect(textOf(tester, 'add-email-problem'), 'Enter a valid e-mail address');
      expect(site.accountUpdates, isEmpty);
    });

    testWidgets('sends the link, then waits: it says so until the link has been opened, and can send again or change the address', (tester) async {
      await show(tester, panel);
      await tester.enterText(find.byKey(const Key('add-email-field')), 'dana@example.com');
      await tap(tester, 'add-email-send');
      expect(textOf(tester, 'add-email-text'), 'We sent a link to dana@example.com. Open it, then come back here.');

      await tap(tester, 'add-email-check');
      expect(textOf(tester, 'add-email-problem'), 'That address is not confirmed yet. Open the link in the e-mail, then try again.');

      await tap(tester, 'add-email-again');
      expect(site.accountUpdates, hasLength(2));

      await tap(tester, 'add-email-change');
      expect(tester.widget<TextField>(find.byKey(const Key('add-email-field'))).controller!.text, 'dana@example.com');
      expect(find.byKey(const Key('add-email-problem')), findsNothing);
    });

    testWidgets('comes back to "check your inbox" if a link is already on its way', (tester) async {
      await tester.runAsync(() => AccountEmailService(site.client).request('dana@example.com'));
      await show(tester, panel);
      expect(textOf(tester, 'add-email-text'), contains('dana@example.com'));
      expect(find.byKey(const Key('add-email-check')), findsOneWidget);
    });

    testWidgets('shows why the link could not be sent, and stays on the form', (tester) async {
      site.failAccountUpdates = true;
      await show(tester, panel);
      await tester.enterText(find.byKey(const Key('add-email-field')), 'dana@example.com');
      await tap(tester, 'add-email-send');
      expect(textOf(tester, 'add-email-problem'), 'We could not send the e-mail. Check your connection and try again.');
      expect(find.byKey(const Key('add-email-field')), findsOneWidget);
    });
  });

  group('where it is asked', () {
    Future<void> addAndConfirm(WidgetTester tester) async {
      await tester.enterText(find.byKey(const Key('add-email-field')), 'dana@example.com');
      await tap(tester, 'add-email-send');
      site.openEmailLink();
      await tap(tester, 'add-email-check');
      await settleCalls(tester);
    }

    testWidgets('buying tickets: asks for the address, then shows the order form', (tester) async {
      site.tables['site_events'] = [eventRow(id: 'e1', title: 'Friday Night', cover: null, start: '2099-10-24T23:00:00Z')];
      await show(tester, const TicketPurchaseScreen(eventId: 'e1', tierId: 't1'));
      expect(find.byKey(const Key('add-email')), findsOneWidget);
      expect(find.text('Sign in to buy tickets'), findsNothing, reason: 'they are signed in');
      await addAndConfirm(tester);
      expect(find.byKey(const Key('add-email')), findsNothing);
      expect(find.text('dana@example.com'), findsWidgets);
    });

    testWidgets('booking a table: asks for the address too', (tester) async {
      site.tables['site_venues'] = [venueRow(id: 'v1', name: 'Club A')];
      final venue = site.tables['site_venues']!.single;
      final table = (venue['site_table_types'] as List).first as Map;
      // 2 October 2099 is a Friday, the day the sample time slot is for.
      await show(tester, TableBookingScreen(venueId: 'v1', tableId: table['id'] as String, dateKey: '2099-10-02', slotId: 's1'));
      expect(find.byKey(const Key('add-email')), findsOneWidget);
      expect(find.text('Sign in to book a table'), findsNothing);
    });

    testWidgets('My Night: asks for the address, then shows the tickets', (tester) async {
      await show(tester, const MyBookingsScreen());
      expect(find.byKey(const Key('add-email')), findsOneWidget);
      expect(find.byKey(const Key('bookings-segments')), findsNothing);
      await addAndConfirm(tester);
      expect(find.byKey(const Key('add-email')), findsNothing);
      expect(find.byKey(const Key('bookings-segments')), findsOneWidget);
    });

    testWidgets('an account that has an e-mail is never asked', (tester) async {
      await tester.runAsync(() => site.signIn(id: 'u2', email: 'sam@example.com'));
      await show(tester, const MyBookingsScreen());
      expect(find.byKey(const Key('add-email')), findsNothing);
      expect(find.byKey(const Key('bookings-segments')), findsOneWidget);
    });
  });
}
