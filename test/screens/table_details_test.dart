import 'package:bottles_up_user/features/tables/screens/venue_screen.dart';
import 'package:bottles_up_user/features/tables/widgets/floor_plan.dart';
import 'package:bottles_up_user/shared/widgets/flyer.dart';
import 'package:bottles_up_user/shared/widgets/site_widgets.dart';
import 'package:bottles_up_user/site/models/venue.dart';
import 'package:bottles_up_user/site/providers/site_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_website.dart';
import '../support/pump_site.dart';

// A table's photo, amenities and policy note on the venue page, and the floor plan on a screen of its own to zoom into.

// Saturday 24 Oct 2026; the venue's Friday slots make 30 Oct the first night.
final now = DateTime(2026, 10, 24);

const floor = Floor(id: 'f1', venueId: 'v1', label: 'Main floor', imageUrl: 'https://img.example/floor.png', sortOrder: 0);

TableType table(String id, double x, {String name = 'T'}) => parseTableType(tableTypeRow(id: id, name: name, floorId: 'f1', x: x, y: 20))!;

String textOf(WidgetTester tester, String key) => tester.widget<Text>(find.byKey(Key(key))).data!;

/// The floor plan's picture never finishes loading in a test, so its spinner would keep pumpAndSettle waiting: pump a few frames instead.
Future<void> frames(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  late FakeWebsite site;
  late List<(String, String)> booked;

  setUp(() {
    site = FakeWebsite();
    booked = [];
    NetworkPicture.imageOverride = (url, fit, width, height) => SizedBox(width: width, height: height, child: const ColoredBox(color: Colors.black));
  });
  tearDown(() => NetworkPicture.imageOverride = null);

  void venueWith(List<Map<String, dynamic>> tables) {
    site.tables['site_venues'] = [venueRow(tables: tables, slots: [slotRow(id: 'early', day: 5, time: '21:00:00')])];
  }

  Future<void> openVenue(WidgetTester tester) => pumpSite(
        tester,
        VenueScreen(venueId: 'v1', now: now, pickNight: (c, v, t) async => null, onBook: (c, v, t, n, s) => booked.add((t.id, s.id))),
        site: site,
        settle: false,
        // Answered here, not by the pretend website: waiting for it would also let the floor plan's picture try the phone's disk, which a test phone does not have.
        overrides: [unavailableTablesProvider.overrideWith((ref, query) async => {'tt2'})],
      ).then((_) => frames(tester));

  group('what a table card shows', () {
    testWidgets('the photo, the amenities and the policy note, when the venue gave them', (tester) async {
      venueWith([
        {...tableTypeRow(), 'image_url': 'https://img.example/booth.jpg', 'amenities': 'Dedicated server, ice and mixers', 'policy_note': 'Arrive before 11pm or the table is released.'},
      ]);
      await openVenue(tester);
      expect(find.byKey(const Key('table-photo-tt1')), findsOneWidget);
      expect(tester.widget<NetworkPicture>(find.descendant(of: find.byKey(const Key('table-photo-tt1')), matching: find.byType(NetworkPicture))).url, 'https://img.example/booth.jpg');
      expect(textOf(tester, 'table-amenities-tt1'), 'Dedicated server, ice and mixers');
      expect(textOf(tester, 'table-policy-tt1'), 'Arrive before 11pm or the table is released.');
    });

    testWidgets('tapping the photo opens it full screen, named as that table', (tester) async {
      venueWith([
        {...tableTypeRow(), 'image_url': 'https://img.example/booth.jpg'},
      ]);
      await openVenue(tester);
      await tester.tap(find.byKey(const Key('table-photo-tt1')));
      await frames(tester);
      final viewer = tester.widget<FlyerViewerScreen>(find.byType(FlyerViewerScreen));
      expect((viewer.url, viewer.what), ('https://img.example/booth.jpg', 'Photo of Booth 1'));
    });

    testWidgets('a table without them shows no gap for them', (tester) async {
      venueWith([tableTypeRow()]);
      await openVenue(tester);
      expect(find.byKey(const Key('table-tt1')), findsOneWidget);
      expect(find.byKey(const Key('table-photo-tt1')), findsNothing);
      expect(find.byKey(const Key('table-amenities-tt1')), findsNothing);
      expect(find.byKey(const Key('table-policy-tt1')), findsNothing);
    });
  });

  group('enlarging the floor plan from the venue page', () {
    setUp(() {
      venueWith([tableTypeRow(floorId: 'f1', x: 10, y: 10), tableTypeRow(id: 'tt2', name: 'Booth 2', floorId: 'f1', x: 50, y: 10, sort: 1), tableTypeRow(id: 'tt3', name: 'Bar stool', sort: 2)]);
      site.tables['site_venue_floors'] = [floorRow(id: 'f1')];
    });

    testWidgets('opens that floor on its own screen, with its tables and which are taken, and books from there', (tester) async {
      await openVenue(tester);
      await tester.tap(find.byKey(const Key('night-2026-10-30')));
      await frames(tester);
      await tester.tap(find.byKey(const Key('slot-early')));
      await frames(tester);

      await tester.tap(find.byKey(const Key('floor-enlarge')));
      await frames(tester);
      final viewer = tester.widget<FloorPlanViewer>(find.byType(FloorPlanViewer));
      expect(viewer.floor.id, 'f1');
      expect([for (final t in viewer.tables) t.id], ['tt1', 'tt2'], reason: 'only the tables placed on this floor');
      expect(viewer.unavailable, {'tt2'});
      expect(viewer.canPick, isTrue);
      viewer.onPick(viewer.tables.first);
      expect(booked, [('tt1', 'early')]);
    });

    testWidgets('before a date and time it opens without letting anything be picked, and closes again', (tester) async {
      await openVenue(tester);
      await tester.tap(find.byKey(const Key('floor-enlarge')));
      await frames(tester);
      expect(find.text('Main floor'), findsOneWidget);
      expect(tester.widget<FloorPlanViewer>(find.byType(FloorPlanViewer)).canPick, isFalse);
      expect(find.byKey(const Key('floor-viewer-pick-first')), findsOneWidget);
      await tester.tap(find.byKey(const Key('floor-viewer-close')));
      await frames(tester);
      expect(find.byType(FloorPlanViewer), findsNothing);
    });

    testWidgets('a venue with no floor plan offers nothing to enlarge', (tester) async {
      venueWith([tableTypeRow()]);
      await openVenue(tester);
      expect(find.byKey(const Key('table-tt1')), findsOneWidget);
      expect(find.byKey(const Key('floor-enlarge')), findsNothing);
    });
  });

  group('the enlarged floor plan', () {
    Future<void> open(WidgetTester tester, {required bool canPick, required List<String> picked, double aspect = 2}) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push<void>(MaterialPageRoute<void>(
              builder: (_) => FloorPlanViewer(
                floor: floor,
                tables: [table('a', 10, name: 'A1'), table('b', 60, name: 'B2')],
                unavailable: const {'b'},
                canPick: canPick,
                onPick: (t) => picked.add(t.id),
                picture: AspectRatio(aspectRatio: aspect, child: const ColoredBox(color: Colors.black)),
              ),
            )),
            child: const Text('open'),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('can be zoomed to five times, and a free table closes it and is picked', (tester) async {
      final picked = <String>[];
      await open(tester, canPick: true, picked: picked);
      final zoom = tester.widget<InteractiveViewer>(find.byKey(const Key('floor-viewer-zoom')));
      expect((zoom.minScale, zoom.maxScale, zoom.constrained), (1.0, 5.0, false));
      expect(find.byKey(const Key('floor-viewer-pick-first')), findsNothing);

      await tester.tap(find.byKey(const Key('spot-b')));
      await tester.pumpAndSettle();
      expect(picked, isEmpty, reason: 'a taken table cannot be picked');
      expect(find.byType(FloorPlanViewer), findsOneWidget);

      await tester.tap(find.byKey(const Key('spot-a')));
      await tester.pumpAndSettle();
      expect(picked, ['a']);
      expect(find.byType(FloorPlanViewer), findsNothing);
    });

    testWidgets('a plan taller than the screen keeps its shape, so the tables stay where they belong', (tester) async {
      await open(tester, canPick: true, picked: [], aspect: 0.25);
      final size = tester.getSize(find.byType(FloorPlan));
      expect((size.width, size.height), (400.0, 1600.0));
    });
  });
}
