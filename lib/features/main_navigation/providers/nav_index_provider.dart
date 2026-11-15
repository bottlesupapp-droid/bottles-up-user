import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The tabs of the main screen, by index. In the design they are Home, Explore, (Create, a button), Inbox and Profile. The older names stay as names for the same
/// places: Events are on Home and Explore, Tables are in Explore, and Bookings are under Profile ("My bookings").
abstract final class MainTab {
  static const int home = 0;
  static const int explore = 1;
  static const int inbox = 2;
  static const int profile = 3;

  static const int events = home;
  static const int tables = explore;
  static const int bookings = profile;
}

/// Controls which bottom-nav tab is currently selected.
/// Other screens can write to this provider to switch tabs programmatically (see [MainTab]).
final mainNavIndexProvider = StateProvider<int>((ref) => MainTab.home);

/// What the Bookings tab shows: tickets for events, or VIP table bookings.
enum BookingsSegment { tickets, tables }

final bookingsSegmentProvider = StateProvider<BookingsSegment>((ref) => BookingsSegment.tickets);
