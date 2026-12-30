import 'package:bottles_up_user/routing/guest_access.dart';
import 'package:flutter_test/flutter_test.dart';

// What someone without an account may open, and where signing in takes them.
void main() {
  test('the tabs, an event, a venue and the legal pages are open to anyone', () {
    for (final path in ['/home', '/events/e1', '/venues/v1', '/profile/terms-conditions', '/profile/privacy-policy']) {
      expect(guestMayOpen(path), isTrue, reason: path);
    }
  });

  test('buying, booking and a person\'s own pages are not', () {
    for (final path in [
      '/events/e1/tickets/t1', '/venues/v1/tables/x/book', '/venues/v1/host', '/payment', '/bookings/b1', '/tickets/o1', //
      '/profile/edit', '/profile/settings', '/profile/data', '/inbox', '/me/bookings', '/create', '/reviews/venue/v1', '/events', '/complete-profile',
    ]) {
      expect(guestMayOpen(path), isFalse, reason: path);
    }
  });

  String? rule(String at, {bool loggedIn = false}) => signInRedirect(loggedIn: loggedIn, uri: Uri.parse(at));

  test('someone without an account reaches an event, and is sent to sign in for a ticket', () {
    expect(rule('/events/e1'), isNull);
    expect(rule('/home'), isNull);
    expect(rule('/events/e1/tickets/t1'), '/login?redirect=%2Fevents%2Fe1%2Ftickets%2Ft1');
    expect(rule('/bookings/b1'), '/login?redirect=%2Fbookings%2Fb1');
  });

  test('the legal links on the sign-in screen open instead of bouncing back to it', () {
    expect(rule('/profile/terms-conditions'), isNull);
    expect(rule('/profile/privacy-policy'), isNull);
  });

  test('the splash and the sign-in screens are left alone', () {
    for (final at in ['/', '/login', '/signup', '/phone-login', '/forgot-password', '/verify-reset-code?email=a@b.co', '/reset-password']) {
      expect(rule(at), isNull, reason: at);
    }
  });

  test('someone signed in is not shown the sign-in screen', () {
    expect(rule('/login', loggedIn: true), '/home');
    expect(rule('/signup', loggedIn: true), '/home');
    expect(rule('/phone-login', loggedIn: true), '/home');
    expect(rule('/events/e1', loggedIn: true), isNull);
  });

  test('signing in goes back to the event or venue the person was on', () {
    expect(afterSignIn('/events/e1'), '/events/e1');
    expect(afterSignIn('/events/e1/tickets/t1'), '/events/e1', reason: 'the event page has a way back to the tabs; the step on top of it has not');
    expect(afterSignIn('/venues/v1?night=2026-12-31'), '/venues/v1?night=2026-12-31');
    expect(afterSignIn('/venues/v1/tables/x/book'), '/venues/v1');
    expect(rule('/login?redirect=%2Fevents%2Fe1', loggedIn: true), '/events/e1');
  });

  test('anything else goes to the tabs, and never outside the app', () {
    for (final to in [null, '', '/home', '/bookings/b1', '/inbox', '/', '/login', '//evil.example/events/1', 'https://evil.example/events/1', 'events/e1']) {
      expect(afterSignIn(to), '/home', reason: '$to');
    }
  });
}
