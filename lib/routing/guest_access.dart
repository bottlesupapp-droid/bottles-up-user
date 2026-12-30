import 'profile_gate.dart';

// Screens that are for signing in: open to anyone, and left alone by the profile rule.
const _publicRoutes = {
  '/',
  '/login',
  '/signup',
  '/phone-login',
  '/forgot-password',
  '/verify-reset-code',
  '/reset-password',
};

// The two legal pages: the sign-in and sign-up screens link to them, so they open without an account.
const _legalPages = {'/profile/terms-conditions', '/profile/privacy-policy'};

final _event = RegExp(r'^/events/[^/]+$');
final _venue = RegExp(r'^/venues/[^/]+$');

/// A sign-in screen (or the splash, or the password reset).
bool isSignInRoute(String path) => _publicRoutes.any((r) => path == r || path.startsWith('$r/'));

/// What someone without an account may open, besides the sign-in screens: the tabs, an event, a venue and the legal pages. Buying a ticket, booking a table and
/// everything of a person's own stays behind the sign-in.
bool guestMayOpen(String path) => path == '/home' || _legalPages.contains(path) || _event.hasMatch(path) || _venue.hasMatch(path);

final _ownPage = RegExp(r'^/(events|venues)/[^/]+');

/// Where signing in leads. Someone who was on an event or a venue goes back to it (a ticket or table step returns to its page); everyone else goes to the tabs.
/// Only pages that offer their own way back to the tabs are returned to, so nobody lands on a screen with no way off it.
String afterSignIn(String? redirect) {
  final safe = safeReturnPath(redirect);
  if (safe == null) return '/home';
  final path = Uri.parse(safe).path;
  final page = _ownPage.firstMatch(path)?.group(0);
  if (page == null) return '/home';
  return page == path ? safe : page;
}

/// The sign-in half of the router's rule. Returns where to go instead of [uri], or null to stay.
String? signInRedirect({required bool loggedIn, required Uri uri}) {
  final path = uri.path;
  if (path == '/') return null;
  if (!loggedIn && !isSignInRoute(path) && !guestMayOpen(path)) return '/login?redirect=${Uri.encodeComponent(uri.toString())}';
  if (loggedIn && (path == '/login' || path == '/signup' || path == '/phone-login')) return afterSignIn(uri.queryParameters['redirect']);
  return null;
}
