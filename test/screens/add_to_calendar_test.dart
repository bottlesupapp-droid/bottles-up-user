import 'dart:async';

import 'package:bottles_up_user/features/discover/logic/calendar.dart';
import 'package:bottles_up_user/features/discover/screens/event_page_screen.dart';
import 'package:bottles_up_user/site/site_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_website.dart';
import '../support/pump_site.dart';

// "Add to calendar" on the event page: the phone's own new-event screen, filled in. What it is filled with, when it is offered, and what is said when it cannot open.
void main() {
  late FakeWebsite site;
  late List<CalendarEntry> added;

  final button = find.byKey(const Key('event-add-calendar'));

  setUp(() {
    site = FakeWebsite();
    added = [];
    site.tables['site_events'] = [eventRow(cover: null)];
    site.tables['site_orders'] = [];
  });

  Future<void> open(WidgetTester tester, {AddToCalendar? add, bool offered = true}) => pumpSite(
        tester,
        const EventPageScreen(eventId: 'e1'),
        site: site,
        overrides: [
          addToCalendarProvider.overrideWithValue(offered
              ? add ??
                  (entry) async {
                    added.add(entry);
                    return true;
                  }
              : null),
        ],
      );

  testWidgets('sits under the date and fills in the title, the times, the place and the link to the event', (tester) async {
    await open(tester);
    expect(tester.getTopLeft(button).dy, greaterThan(tester.getTopLeft(find.byKey(const Key('event-when'))).dy));
    expect(tester.getTopLeft(button).dy, lessThan(tester.getTopLeft(find.byKey(const Key('event-where'))).dy));

    await tester.tap(button);
    await tester.pumpAndSettle();
    final entry = added.single;
    expect(entry.title, 'Friday Night');
    expect(entry.start.toUtc(), DateTime.utc(2099, 10, 24, 23));
    expect(entry.end.toUtc(), DateTime.utc(2099, 10, 25, 5));
    expect(entry.location, 'Club A, 1 King St W, Toronto');
    expect(entry.link, eventPageUri('e1').toString());
    expect(find.byType(SnackBar), findsNothing);
  });

  for (final (name, end) in [('no end', null), ('an end that is not after the start', '2099-10-24T23:00:00Z')]) {
    testWidgets('an event with $name is put down as four hours', (tester) async {
      site.tables['site_events'] = [eventRow(cover: null, end: end)];
      await open(tester);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(added.single.end.toUtc(), DateTime.utc(2099, 10, 25, 3));
    });
  }

  testWidgets('an event with no venue name gives the address alone', (tester) async {
    site.tables['site_events'] = [eventRow(cover: null, venue: '')];
    await open(tester);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(added.single.location, '1 King St W, Toronto');
  });

  testWidgets('is not offered for an event that has ended', (tester) async {
    site.tables['site_events'] = [eventRow(cover: null, start: '2020-01-01T22:00:00Z', end: '2020-01-02T03:00:00Z')];
    await open(tester);
    expect(find.byKey(const Key('event-over')), findsOneWidget);
    expect(button, findsNothing);
  });

  testWidgets('is not offered on a phone that cannot do it', (tester) async {
    await open(tester, offered: false);
    expect(find.byKey(const Key('event-when')), findsOneWidget);
    expect(button, findsNothing);
  });

  testWidgets('says so when the phone has no calendar to open', (tester) async {
    await open(tester, add: (e) async => false);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('We could not open your calendar.'), findsOneWidget);
  });

  testWidgets('says so when opening it fails', (tester) async {
    await open(tester, add: (e) async => throw PlatformException(code: 'boom'));
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('We could not open your calendar.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('says nothing while the phone has not answered (an iPhone never does)', (tester) async {
    await open(tester, add: (e) => Completer<bool>().future);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
    expect(button, findsOneWidget);
  });

  group('which phones can', () {
    test('every Android phone, and iPhones from iOS 17', () {
      bool ios(String version) => canAddToCalendar(platform: TargetPlatform.iOS, version: version);
      expect(canAddToCalendar(platform: TargetPlatform.android, version: ''), isTrue);
      expect(ios('Version 17.0 (Build 21A329)'), isTrue);
      expect(ios('Version 26.1 (Build 23B85)'), isTrue);
      expect(ios('Version 16.7.2 (Build 20H115)'), isFalse);
      expect(ios('Version 15.0 (Build 19A346)'), isFalse);
      expect(ios('unknown'), isFalse);
      expect(canAddToCalendar(platform: TargetPlatform.macOS, version: 'Version 26.0'), isFalse);
    });

    test('on a phone that can, the details reach the phone\'s calendar plugin', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final calls = <MethodCall>[];
      const channel = MethodChannel('add_2_calendar');
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final add = container.read(addToCalendarProvider)!;
      final ok = await add(CalendarEntry(title: 'Friday Night', start: DateTime.utc(2099, 10, 24, 23), end: DateTime.utc(2099, 10, 25, 5), location: 'Club A', link: 'https://example.test/events/e1'));
      expect(ok, isTrue);
      expect(calls.single.method, 'add2Cal');
      final sent = Map<String, dynamic>.from(calls.single.arguments as Map);
      expect(sent['title'], 'Friday Night');
      expect(sent['startDate'], DateTime.utc(2099, 10, 24, 23).millisecondsSinceEpoch);
      expect(sent['endDate'], DateTime.utc(2099, 10, 25, 5).millisecondsSinceEpoch);
      expect(sent['location'], 'Club A');
      expect(sent['desc'], 'https://example.test/events/e1');
      expect(sent['allDay'], isFalse);
    });
  });
}
