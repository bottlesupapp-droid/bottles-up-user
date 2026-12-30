import 'package:bottles_up_user/features/auth/providers/auth_provider.dart';
import 'package:bottles_up_user/features/main_navigation/screens/main_navigation_screen.dart';
import 'package:bottles_up_user/routing/guest_access.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/fake_website.dart';
import '../support/pump_site.dart';
import '../support/pump_social.dart';

/// The sign-in, without Supabase: [succeed] is the person getting in.
class _Auth extends Auth {
  @override
  Future<bool> build() async => false;

  void succeed() => state = const AsyncData(true);
}

void main() {
  late FakeWebsite site;

  setUp(() {
    site = FakeWebsite();
    site.tables['site_events'] = [
      eventRow(id: 'e1', title: 'Friday Night', cover: null, start: '2099-10-24T23:00:00Z'),
    ];
    site.tables['site_venues'] = [venueRow(id: 'v1', name: 'Club A')];
    site.rpcs['venue_ratings'] = (_) => ok(<Object>[]);
  });

  String path(GoRouter r) => r.routerDelegate.currentConfiguration.last.matchedLocation;

  Iterable<String> asked() => site.tableRequests.map((r) => r.table);

  Future<GoRouter> shell(WidgetTester tester, {Map<String, bool> features = const {}}) async {
    final router = await openSocial(tester, site, '/', features: features, fullPage: const MainNavigationScreen(), settle: false, guest: true);
    await settleCalls(tester);
    return router;
  }

  Future<void> goTo(WidgetTester tester, String tab) async {
    await tester.tap(find.byKey(Key('nav-$tab')));
    await tester.pumpAndSettle();
  }

  testWidgets('without an account Home shows the events and a way to sign in, and asks for nobody\'s bookings', (tester) async {
    await shell(tester);
    expect(find.text('Friday Night'), findsOneWidget);
    expect(find.byKey(const Key('home-sign-in')), findsOneWidget);
    expect(find.byKey(const Key('my-night')), findsNothing);
    expect(asked(), isNot(contains('site_orders')));
    expect(asked(), isNot(contains('site_table_bookings')));
  });

  testWidgets('My Night and Profile ask for a sign-in, and Profile still opens the legal pages', (tester) async {
    await shell(tester);
    await goTo(tester, 'my night');
    expect(find.text('Sign in to see My Night'), findsOneWidget);
    expect(find.byKey(const Key('bookings-segments')), findsNothing);
    await goTo(tester, 'profile');
    expect(find.byKey(const Key('guest-profile')), findsOneWidget);
    expect(find.byKey(const Key('profile-list')), findsNothing);
    expect(find.byKey(const Key('guest-privacy')), findsOneWidget);
    expect(find.byKey(const Key('guest-terms')), findsOneWidget);
    expect(asked(), isNot(contains('site_orders')));
  });

  testWidgets('with the social side switched on, a guest still has the plain tabs', (tester) async {
    await shell(tester, features: const {'social': true});
    expect(find.byKey(const Key('nav-my night')), findsOneWidget);
    expect(find.byKey(const Key('nav-create')), findsNothing);
    expect(site.rpcRequests.map((r) => r.name), isNot(contains('profile_my_profiles')));
  });

  group('the way through the sign-in', () {
    late _Auth auth;

    Future<GoRouter> openAt(WidgetTester tester, String location) async {
      auth = _Auth();
      final router = await openSocial(
        tester,
        site,
        location,
        features: const {},
        guest: true,
        settle: false,
        redirect: (context, state) => signInRedirect(loggedIn: false, uri: state.uri),
        overrides: [authProvider.overrideWith(() => auth), signedInAuth()],
      );
      await settleCalls(tester);
      await tester.pumpAndSettle();
      return router;
    }

    testWidgets('a guest opens an event, is asked to sign in for a ticket, and can close that again', (tester) async {
      final router = await openAt(tester, '/events/e1');
      expect(find.byKey(const Key('event-page')), findsOneWidget);
      expect(asked(), isNot(contains('site_orders')));

      router.push('/events/e1/tickets/t1');
      await tester.pumpAndSettle();
      expect(find.text('Welcome Back'), findsOneWidget);

      await tester.tap(find.byKey(const Key('login-close')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('event-page')), findsOneWidget);
      expect(find.text('Welcome Back'), findsNothing);
    });

    testWidgets('signing in there goes back to the event, with a way home from it', (tester) async {
      final router = await openAt(tester, '/events/e1');
      router.push('/events/e1/tickets/t1');
      await tester.pumpAndSettle();

      auth.succeed();
      await settleCalls(tester);
      await tester.pumpAndSettle();
      expect(path(router), '/events/e1');
      expect(find.byKey(const Key('event-page')), findsOneWidget);
      expect(find.byKey(const Key('go-home')), findsOneWidget);
    });

    testWidgets('the sign-in screen offers browsing without an account', (tester) async {
      final router = await openAt(tester, '/login');
      expect(find.byKey(const Key('login-close')), findsNothing, reason: 'nothing is under it');
      await tester.ensureVisible(find.byKey(const Key('browse-guest')));
      await tester.tap(find.byKey(const Key('browse-guest')));
      await settleCalls(tester);
      expect(path(router), '/home');
    });

    testWidgets('a venue opened from a link has a button back to the tabs', (tester) async {
      final router = await openAt(tester, '/venues/v1');
      expect(path(router), '/venues/v1');
      await tester.tap(find.byKey(const Key('go-home')));
      await settleCalls(tester);
      expect(path(router), '/home');
    });
  });
}
