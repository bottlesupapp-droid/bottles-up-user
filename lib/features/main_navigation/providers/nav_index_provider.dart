import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The tabs of the main screen, by index: Home, Explore, My Night and Profile. The older names stay as names for the same places: Events are on Home and Explore,
/// and Tables are in Explore.
abstract final class MainTab {
  static const int home = 0;
  static const int explore = 1;
  static const int bookings = 2;
  static const int profile = 3;

  static const int events = home;
  static const int tables = explore;
}

/// Controls which bottom-nav tab is currently selected.
/// Other screens can write to this provider to switch tabs programmatically (see [MainTab]).
final mainNavIndexProvider = StateProvider<int>((ref) => MainTab.home);

/// What My Night shows: tickets for events, or VIP table bookings.
enum BookingsSegment { tickets, tables }

final bookingsSegmentProvider = StateProvider<BookingsSegment>((ref) => BookingsSegment.tickets);
