import 'package:bottles_up_user/features/main_navigation/providers/nav_index_provider.dart';
import 'package:bottles_up_user/features/main_navigation/screens/main_navigation_screen.dart';
import 'package:bottles_up_user/features/tickets_site/screens/ticket_purchase_screen.dart';
import 'package:bottles_up_user/site/models/checkout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ionicons/ionicons.dart';

import '../support/fake_website.dart';
import '../support/pump_site.dart';
import '../support/pump_social.dart';

// The customer app with the social features switched off (as in production today): Home, Explore, My Night and Profile. Only what is built is drawn. The
// design's other places (Create, Inbox, stories, reels, filters, followers...) come back when each is built, never as a "Coming soon" stand-in: Apple rejects
// those.

void main() {
  late FakeWebsite site;

  setUp(() {
    site = FakeWebsite();
    site.tables['site_events'] = [
      eventRow(id: 'e1', title: 'Friday Night', cover: null, category: 'Nightlife', start: '2099-10-24T23:00:00Z'),
      eventRow(id: 'e2', title: 'Sunday Brunch', cover: null, category: 'Day party', venue: 'Rooftop', lineup: const ['Mia Moon'], start: '2099-10-26T16:00:00Z'),
    ];
    site.tables['site_venues'] = [venueRow(id: 'v1', name: 'Club A'), venueRow(id: 'v2', name: 'Lounge B')];
    site.tables['site_table_bookings'] = [];
    site.tables['site_orders'] = [];
    site.rpcs['venue_ratings'] = (_) => ok(<Object>[]);
  });

  /// The profile screen draws the person's picture from the internet, which a test cannot reach: that is not what is being tested.
  void quietNetworkImages() {
    final original = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exception is NetworkImageLoadException) return;
      original?.call(details);
    };
    addTearDown(() => FlutterError.onError = original);
  }

  String path(GoRouter r) => r.routerDelegate.currentConfiguration.last.matchedLocation;

  Future<GoRouter> open(WidgetTester tester) async {
    quietNetworkImages();
    final router = await openSocial(tester, site, '/', features: const {}, fullPage: const MainNavigationScreen(), settle: false, overrides: [signedInAuth()]);
    await settleCalls(tester);
    return router;
  }

  Future<void> goTo(WidgetTester tester, String tab) async {
    await tester.tap(find.byKey(Key('nav-$tab')));
    await tester.pumpAndSettle();
  }

  testWidgets('the bar has Home, Explore, My Night and Profile, and Home is open first', (tester) async {
    await open(tester);
    for (final label in ['home', 'explore', 'my night', 'profile']) {
      expect(find.byKey(Key('nav-$label')), findsOneWidget, reason: label);
    }
    for (final gone in ['create', 'inbox', 'events', 'tables', 'bookings']) {
      expect(find.byKey(Key('nav-$gone')), findsNothing, reason: 'there is no $gone tab');
    }
    expect(find.byKey(const Key('home-list')), findsOneWidget);
    expect(find.byKey(const Key('social-pages')), findsNothing, reason: 'this is not the social layout');
  });

  testWidgets('the tab that is lit is the page that is open', (tester) async {
    await open(tester);
    expect(find.byIcon(Ionicons.home), findsOneWidget, reason: 'Home is lit first');
    await goTo(tester, 'explore');
    expect(find.byIcon(Ionicons.search), findsOneWidget);
    expect(find.byIcon(Ionicons.home), findsNothing);
    await goTo(tester, 'my night');
    expect(find.byIcon(Ionicons.ticket), findsOneWidget);
    expect(find.byKey(const Key('my-night-heading')), findsOneWidget);
    await goTo(tester, 'profile');
    expect(find.byIcon(Ionicons.person), findsOneWidget);
    expect(find.byKey(const Key('profile-list')), findsOneWidget);
  });

  testWidgets('no tab says "Coming soon" or draws a control for something that is not built', (tester) async {
    await open(tester);
    final gone = [
      'home-reels', 'home-notifications', 'home-your-story', 'home-posts-soon', //
      'explore-saved', 'explore-city', 'kind-djs', 'kind-opportunities', 'quick-filters', 'quick-tonight', 'quick-under30', 'quick-afro', 'explore-sort', 'explore-layout', //
      'profile-share', 'stat-followers', 'profile-highlights', 'profile-posts-soon', 'posts-grid',
    ];
    for (final tab in ['home', 'explore', 'my night', 'profile']) {
      await goTo(tester, tab);
      expect(find.text('Coming soon'), findsNothing, reason: tab);
      for (final key in gone) {
        expect(find.byKey(Key(key), skipOffstage: false), findsNothing, reason: '$key (looking from $tab)');
      }
    }
  });

  group('Home', () {
    testWidgets('shows the events that are on as posts', (tester) async {
      await open(tester);
      expect(find.byKey(const Key('post-e1')), findsOneWidget);
      expect(find.byKey(const Key('post-e2')), findsOneWidget);
      expect(find.text('Friday Night'), findsOneWidget);
    });

    testWidgets('an event post opens that event\'s page', (tester) async {
      final router = await open(tester);
      await tester.tap(find.byKey(const Key('post-e1')));
      await tester.pumpAndSettle();
      expect(path(router), '/events/e1');
    });

    testWidgets('no events says so, not a blank page', (tester) async {
      site.tables['site_events'] = [];
      await open(tester);
      expect(find.text('No events right now'), findsOneWidget);
    });
  });

  group('Explore', () {
    Future<void> goExplore(WidgetTester tester) async {
      await open(tester);
      await goTo(tester, 'explore');
    }

    String count(WidgetTester tester) => tester.widget<Text>(find.byKey(const Key('explore-count'))).data!;

    testWidgets('lists the events and the venues, with how many places there are', (tester) async {
      await goExplore(tester);
      expect(find.byKey(const Key('explore-search')), findsOneWidget);
      expect(count(tester), '4 places');
    });

    testWidgets('the kind chips narrow the list to events or to venues', (tester) async {
      await goExplore(tester);
      await tester.tap(find.byKey(const Key('kind-venues')));
      await tester.pumpAndSettle();
      expect(count(tester), '2 places');
      expect(find.byKey(const Key('event-e1')), findsNothing);
      await tester.tap(find.byKey(const Key('kind-events')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('event-e1')), findsOneWidget);
      expect(find.text('Lounge B'), findsNothing);
    });

    testWidgets('searching narrows the list, and nothing found says so', (tester) async {
      await goExplore(tester);
      await tester.enterText(find.byKey(const Key('explore-search')), 'brunch');
      await tester.pump();
      expect(count(tester), '1 place');
      expect(find.byKey(const Key('event-e2')), findsOneWidget);
      expect(find.byKey(const Key('event-e1')), findsNothing);
      await tester.enterText(find.byKey(const Key('explore-search')), 'zzzz');
      await tester.pump();
      expect(find.text('Nothing matches'), findsOneWidget);
    });
  });

  group('My Night', () {
    testWidgets('is the person\'s tickets and tables, one switch apart', (tester) async {
      await open(tester);
      await goTo(tester, 'my night');
      expect(find.text('No tickets yet'), findsOneWidget);
      await tester.tap(find.byKey(const Key('segment-tables')));
      await tester.pumpAndSettle();
      expect(find.text('No table bookings yet'), findsOneWidget);
    });

    testWidgets('is where the app goes when another screen asks to show the bookings (after paying)', (tester) async {
      await open(tester);
      final container = ProviderScope.containerOf(tester.element(find.byType(MainNavigationScreen)));
      container.read(mainNavIndexProvider.notifier).state = MainTab.bookings;
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('my-night-heading')), findsOneWidget);
      expect(find.byIcon(Ionicons.ticket), findsOneWidget, reason: 'and the tab is lit');
    });
  });

  // The whole way, with the app's own routes: the shell stays underneath the payment page, and is what the person comes back to.
  testWidgets('after paying for a ticket, "View my tickets" comes back to the My Night tab', (tester) async {
    quietNetworkImages();
    site.functions['site-booking-status'] = (b) => (status: 200, body: {
          'status': 'paid',
          'ticket': {'ticketCode': 'BU-ABCD2345', 'customerName': 'Dana Lee', 'customerEmail': 'dana@example.com', 'quantity': 1, 'discountCents': 0, 'tierName': 'General', 'eventTitle': 'Friday Night', 'venueName': 'Club A', 'startDate': '2099-10-24T23:00:00Z'},
        });
    final router = await openSocial(tester, site, '/home', features: const {}, settle: false, overrides: [signedInAuth()]);
    await settleCalls(tester);
    router.push('/payment',
        extra: PaymentWaitArgs(
            eventId: 'e1', tierId: 't1', eventTitle: 'Friday Night', start: CheckoutStart(url: Uri.parse('https://checkout.stripe.com/c/pay/cs_test_a1B2c3D4'), sessionId: 'cs_test_a1B2c3D4'), startedAt: DateTime.utc(2099, 10, 20, 12)));
    await tester.pump();
    for (var i = 0; i < 8 && find.byKey(const Key('view-tickets')).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(seconds: 3));
      await settleCalls(tester);
    }
    await tester.tap(find.byKey(const Key('view-tickets')));
    await settleCalls(tester);
    await tester.pumpAndSettle();
    expect(path(router), '/home');
    expect(find.byKey(const Key('my-night-heading')), findsOneWidget);
    expect(find.byIcon(Ionicons.ticket), findsOneWidget, reason: 'the My Night tab is lit');
  });

  group('Profile', () {
    testWidgets('shows how many tickets and tables the person has', (tester) async {
      await open(tester);
      await goTo(tester, 'profile');
      expect(find.byKey(const Key('stat-tickets')), findsOneWidget);
      expect(find.byKey(const Key('stat-tables')), findsOneWidget);
    });

    testWidgets('still has its My Night row (the social layout has no tab for it)', (tester) async {
      final router = await open(tester);
      await goTo(tester, 'profile');
      await tester.ensureVisible(find.byKey(const Key('profile-my-bookings')));
      await tester.tap(find.byKey(const Key('profile-my-bookings')));
      await tester.pumpAndSettle();
      expect(path(router), '/me/bookings');
      expect(find.text('My Night'), findsWidgets);
    });

    testWidgets('the menu button opens Settings', (tester) async {
      final router = await open(tester);
      await goTo(tester, 'profile');
      await tester.tap(find.byKey(const Key('profile-menu')));
      await tester.pumpAndSettle();
      expect(path(router), '/profile/settings');
    });
  });
}
