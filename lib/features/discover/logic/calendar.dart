import 'dart:io' show Platform;

import 'package:add_2_calendar/add_2_calendar.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../site/models/site_event.dart';
import '../../../site/site_config.dart';

/// What "Add to calendar" fills into the phone's own "new event" screen. The person saves it there or closes it; the app reads nothing from the calendar.
class CalendarEntry {
  const CalendarEntry({required this.title, required this.start, required this.end, required this.location, required this.link});

  final String title;
  final DateTime start;
  final DateTime end;
  final String location;
  final String link;
}

/// An event with no end (or one that ends before it starts) is put down as four hours, which the person can change before saving.
CalendarEntry calendarEntryFor(SiteEvent e) {
  final end = e.end;
  return CalendarEntry(
    title: e.title,
    start: e.start,
    end: end != null && end.isAfter(e.start) ? end : e.start.add(const Duration(hours: 4)),
    location: [if (e.venueName.isNotEmpty) e.venueName, if (e.address != null) e.address!].join(', '),
    link: eventPageUri(e.id).toString(),
  );
}

/// Whether the phone can open its "new event" screen for the app. An iPhone needs iOS 17 or later: from there Apple's screen works without the app being given the calendar, and without
/// the contacts permission the older screen can ask for. [version] is what the system says about itself ("Version 17.4 (Build 21E213)").
bool canAddToCalendar({required TargetPlatform platform, required String version}) {
  if (platform == TargetPlatform.android) return true;
  if (platform != TargetPlatform.iOS) return false;
  final major = int.tryParse(RegExp(r'\d+').firstMatch(version)?.group(0) ?? '');
  return major != null && major >= 17;
}

/// Opens the screen. Answers false when the phone has no calendar to open; an iPhone does not answer at all, so nothing waits for it.
typedef AddToCalendar = Future<bool> Function(CalendarEntry entry);

/// Null on a phone where the app cannot offer it. Replaced in tests.
final addToCalendarProvider = Provider<AddToCalendar?>((ref) {
  if (kIsWeb || !canAddToCalendar(platform: defaultTargetPlatform, version: Platform.operatingSystemVersion)) return null;
  return (entry) => Add2Calendar.addEvent2Cal(Event(
        title: entry.title,
        startDate: entry.start,
        endDate: entry.end,
        location: entry.location,
        description: entry.link,
        iosParams: IOSParams(url: entry.link),
      ));
});
