import 'package:bottles_up_user/features/main_navigation/screens/main_navigation_screen.dart';
import 'package:bottles_up_user/core/ui/bu_coming_soon.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ionicons/ionicons.dart';

import '../support/fake_website.dart';
import '../support/pump_site.dart';
import '../support/pump_social.dart';

// The customer app with the social features switched off (as in production today) now has the design's five places: Home, Explore, Create (a button), Inbox
// and Profile. What is real (events, venues, bookings, the profile) keeps working; what the design shows but the app has not built says "Coming soon" and saves
// or sends nothing.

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

  /// Everything the app wrote to the website since the test began: a "Coming soon" place must add nothing to this.
  List<String> writes() => [
        for (final r in site.tableRequests)
          if (r.method != 'GET') '${r.method} ${r.table}',
        for (final r in site.functionRequests) 'function ${r.name}',
      ];

  testWidgets('the bar has Home, Explore, Create, Inbox and Profile, and Home is open first', (tester) async {
    await open(tester);
    for (final label in ['Home', 'Explore', 'Create', 'Inbox', 'Profile']) {
      expect(find.byKey(Key('nav-${label.toLowerCase()}')), findsOneWidget, reason: label);
    }
    for (final old in ['events', 'tables', 'bookings']) {
      expect(find.byKey(Key('nav-$old')), findsNothing, reason: 'the old $old tab is gone');
    }
    expect(find.byKey(const Key('home-list')), findsOneWidget);
    expect(find.byKey(const Key('social-pages')), findsNothing, reason: 'this is not the social layout');
  });

  testWidgets('the tab that is lit is the page that is open (Create sits between Explore and Inbox without shifting the others)', (tester) async {
    await open(tester);
    expect(find.byIcon(Ionicons.home), findsOneWidget, reason: 'Home is lit first');
    await tester.tap(find.byKey(const Key('nav-explore')));
    await tester.pumpAndSettle();
    expect(find.byIcon(Ionicons.search), findsOneWidget);
    expect(find.byIcon(Ionicons.home), findsNothing);
    await tester.tap(find.byKey(const Key('nav-inbox')));
    await tester.pumpAndSettle();
    expect(find.byIcon(Ionicons.chatbubble), findsOneWidget);
    expect(find.text('Your Inbox is on its way'), findsOneWidget);
    await tester.tap(find.byKey(const Key('nav-profile')));
    await tester.pumpAndSettle();
    expect(find.byIcon(Ionicons.person), findsOneWidget);
    expect(find.byKey(const Key('profile-list')), findsOneWidget);
  });

  group('Home', () {
    testWidgets('shows the events that are on as posts, and says what is not built yet', (tester) async {
      await open(tester);
      expect(find.byKey(const Key('post-e1')), findsOneWidget);
      expect(find.byKey(const Key('post-e2')), findsOneWidget);
      expect(find.text('Friday Night'), findsOneWidget);
      expect(find.byKey(const Key('home-your-story')), findsOneWidget);
      expect(find.byKey(const Key('home-posts-soon')), findsOneWidget);
      expect(find.text('Coming soon'), findsWidgets);
    });

    testWidgets('an event post opens that event\'s page', (tester) async {
      final router = await open(tester);
      await tester.tap(find.byKey(const Key('post-e1')));
      await tester.pumpAndSettle();
      expect(path(router), '/events/e1');
    });

    testWidgets('reels and notifications each open a "Coming soon" sheet that can be closed, and save nothing', (tester) async {
      await open(tester);
      for (final key in ['home-reels', 'home-notifications']) {
        await tester.tap(find.byKey(Key(key)));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('coming-soon-close')), findsOneWidget, reason: key);
        await tester.tap(find.byKey(const Key('coming-soon-close')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('coming-soon-close')), findsNothing, reason: key);
      }
      expect(writes(), isEmpty);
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
      await tester.tap(find.byKey(const Key('nav-explore')));
      await tester.pumpAndSettle();
    }

    testWidgets('lists the events and the venues, with how many places there are', (tester) async {
      await goExplore(tester);
      expect(find.byKey(const Key('explore-search')), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const Key('explore-count'))).textSpan!.toPlainText(), startsWith('4 places'));
    });

    testWidgets('the kind chips narrow the list to events or to venues', (tester) async {
      await goExplore(tester);
      await tester.tap(find.byKey(const Key('kind-venues')));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(find.byKey(const Key('explore-count'))).textSpan!.toPlainText(), startsWith('2 places'));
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
      expect(find.byKey(const Key('event-e2')), findsOneWidget);
      expect(find.byKey(const Key('event-e1')), findsNothing);
      await tester.enterText(find.byKey(const Key('explore-search')), 'zzzz');
      await tester.pump();
      expect(find.text('Nothing matches'), findsOneWidget);
    });

    testWidgets('"DJs & services", "Opportunities" and the city say "Coming soon" and change nothing', (tester) async {
      await goExplore(tester);
      for (final key in ['kind-djs', 'kind-opportunities', 'explore-city']) {
        await tester.ensureVisible(find.byKey(Key(key)));
        await tester.tap(find.byKey(Key(key)));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('coming-soon-close')), findsOneWidget, reason: key);
        await tester.tap(find.byKey(const Key('coming-soon-close')));
        await tester.pumpAndSettle();
      }
      expect(tester.widget<Text>(find.byKey(const Key('explore-count'))).textSpan!.toPlainText(), startsWith('4 places'), reason: 'the list is as it was');
      expect(writes(), isEmpty);
    });

    testWidgets('the saved button, the quick filters, the sort and the grid/list switch all say "Coming soon" and change nothing', (tester) async {
      await goExplore(tester);
      for (final key in ['explore-saved', 'quick-filters', 'quick-tonight', 'quick-under30', 'quick-afro', 'explore-sort', 'explore-layout']) {
        await tester.ensureVisible(find.byKey(Key(key)));
        await tester.tap(find.byKey(Key(key)));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('coming-soon-close')), findsOneWidget, reason: key);
        await tester.tap(find.byKey(const Key('coming-soon-close')));
        await tester.pumpAndSettle();
      }
      expect(tester.widget<Text>(find.byKey(const Key('explore-count'))).textSpan!.toPlainText(), startsWith('4 places'), reason: 'the list is as it was');
      expect(writes(), isEmpty);
    });
  });

  group('Create', () {
    testWidgets('is a button, not a page: it opens a sheet with Post, Story and Reel, each "Coming soon", and stays on the tab', (tester) async {
      await open(tester);
      await tester.tap(find.byKey(const Key('nav-create')));
      await tester.pumpAndSettle();
      for (final key in ['create-post', 'create-story', 'create-reel']) {
        expect(find.byKey(Key(key)), findsOneWidget, reason: key);
      }
      expect(find.descendant(of: find.byType(BottomSheet), matching: find.text('Coming soon')), findsNWidgets(3), reason: 'one on each choice');
      await tester.tap(find.byKey(const Key('create-story')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('coming-soon-close')), findsOneWidget, reason: 'the choice says what it will be');
      await tester.tap(find.byKey(const Key('coming-soon-close')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('home-list')), findsOneWidget, reason: 'still on Home');
      expect(writes(), isEmpty);
    });
  });

  group('Inbox', () {
    testWidgets('says it is on its way, asks the website for nothing and has controls that only say "Coming soon"', (tester) async {
      await open(tester);
      final before = site.rpcRequests.length + site.tableRequests.length;
      await tester.tap(find.byKey(const Key('nav-inbox')));
      await tester.pumpAndSettle();
      expect(find.text('Your Inbox is on its way'), findsOneWidget);
      expect(find.text('Messages'), findsWidgets);
      expect(find.text('Requests'), findsWidgets);
      expect(site.rpcRequests.length + site.tableRequests.length, before, reason: 'no messages are fetched: there are none to fetch');
      await tester.tap(find.byKey(const Key('inbox-compose')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('coming-soon-close')), findsOneWidget);
      expect(writes(), isEmpty);
    });
  });

  group('Profile', () {
    testWidgets('keeps the person\'s tickets and tables, and Followers says "Coming soon"', (tester) async {
      await open(tester);
      await tester.tap(find.byKey(const Key('nav-profile')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('stat-tickets')), findsOneWidget);
      expect(find.byKey(const Key('stat-tables')), findsOneWidget);
      expect(find.byKey(const Key('stat-followers')), findsOneWidget);
      expect(find.byKey(const Key('profile-highlights')), findsOneWidget);
      final followers = find.ancestor(of: find.byKey(const Key('stat-followers')), matching: find.byType(Column)).first;
      expect(find.descendant(of: followers, matching: find.byType(BuComingSoonPill)), findsOneWidget, reason: 'Followers is not built');
      final tickets = find.ancestor(of: find.byKey(const Key('stat-tickets')), matching: find.byType(Column)).first;
      expect(find.descendant(of: tickets, matching: find.byType(BuComingSoonPill)), findsNothing, reason: 'Tickets are real');
    });

    testWidgets('My bookings is a row here, since Bookings is no longer a tab', (tester) async {
      final router = await open(tester);
      await tester.tap(find.byKey(const Key('nav-profile')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('profile-my-bookings')));
      await tester.tap(find.byKey(const Key('profile-my-bookings')));
      await tester.pumpAndSettle();
      expect(path(router), '/me/bookings');
      expect(find.text('Tickets and bookings'), findsOneWidget);
    });

    testWidgets('highlights and the four views of posts say "Coming soon", and the grid it is on is not a button', (tester) async {
      await open(tester);
      await tester.tap(find.byKey(const Key('nav-profile')));
      await tester.pumpAndSettle();
      for (final key in ['highlight-recaps', 'highlight-members', 'highlight-city', 'highlight-new', 'posts-reels', 'posts-reposts', 'posts-tagged']) {
        await tester.ensureVisible(find.byKey(Key(key)));
        await tester.tap(find.byKey(Key(key)));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('coming-soon-close')), findsOneWidget, reason: key);
        await tester.tap(find.byKey(const Key('coming-soon-close')));
        await tester.pumpAndSettle();
      }
      await tester.ensureVisible(find.byKey(const Key('posts-grid')));
      await tester.tap(find.byKey(const Key('posts-grid')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('coming-soon-close')), findsNothing, reason: 'it is the view that is already open');
      expect(find.byKey(const Key('profile-posts-soon')), findsOneWidget);
      expect(writes(), isEmpty);
    });

    testWidgets('the menu button opens Settings', (tester) async {
      final router = await open(tester);
      await tester.tap(find.byKey(const Key('nav-profile')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('profile-menu')));
      await tester.pumpAndSettle();
      expect(path(router), '/profile/settings');
    });

    testWidgets('the share button says "Coming soon"', (tester) async {
      await open(tester);
      await tester.tap(find.byKey(const Key('nav-profile')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('profile-share')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('coming-soon-close')), findsOneWidget);
      expect(writes(), isEmpty);
    });
  });
}
