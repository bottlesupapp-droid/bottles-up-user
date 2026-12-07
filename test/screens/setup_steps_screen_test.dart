import 'dart:typed_data';

import 'package:bottles_up_user/features/onboarding/screens/setup_steps_screen.dart';
import 'package:bottles_up_user/features/onboarding/setup_steps.dart';
import 'package:bottles_up_user/features/profile/widgets/choose_photo.dart';
import 'package:bottles_up_user/site/providers/site_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/fake_website.dart';
import '../support/photos.dart';
import '../support/pump_site.dart';

// Add a photo, say your city, three things to know. Each can be skipped; Back goes back; at the end the account is marked so the steps never return.
void main() {
  late FakeWebsite site;
  late SetupSteps steps;
  Uint8List? picked;

  const oldPhoto = 'https://site.test/storage/v1/object/public/media/profiles/users/u1/avatar_1.jpg';

  setUp(() async {
    site = FakeWebsite();
    steps = SetupSteps();
    picked = halves();
    site.tables['profiles'] = [
      {'id': 'u1', 'name': 'Dana Lee', 'city': null, 'avatar_url': null}
    ];
    await site.signIn(createdAt: DateTime.now().toUtc().toIso8601String());
  });

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(initialLocation: setupStepsPath, routes: [
      GoRoute(path: setupStepsPath, builder: (_, __) => const SetupStepsScreen()),
      GoRoute(path: '/home', builder: (_, __) => const Scaffold(body: Text('home', key: Key('home')))),
    ]);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        siteClientProvider.overrideWithValue(site.client),
        setupStepsProvider.overrideWithValue(steps),
        pickPhotoProvider.overrideWithValue(() async => picked),
      ],
      child: MaterialApp.router(routerConfig: router),
    ));
    await settleCalls(tester);
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(Key(key)));
    await tester.tap(find.byKey(Key(key)));
    await tester.pump();
    await settleCalls(tester);
    await tester.pump(const Duration(milliseconds: 400));
  }

  String textOf(WidgetTester tester, String key) => tester.widget<Text>(find.byKey(Key(key))).data!;

  Future<void> choosePhoto(WidgetTester tester) async {
    await tap(tester, 'setup-choose-photo');
    await settleCalls(tester);
    await tester.pump(const Duration(milliseconds: 400));
    await tap(tester, 'crop-use');
    await settleCalls(tester);
    await settleCalls(tester);
    await tester.pump(const Duration(milliseconds: 400));
  }

  List<TableRequest> writes() => [
        for (final r in site.forTable('profiles'))
          if (r.method == 'PATCH') r,
      ];

  group('moving through the steps', () {
    testWidgets('three steps: Continue goes on, Back goes back, and the last one has three things to know and no Skip', (tester) async {
      await open(tester);
      expect(textOf(tester, 'setup-progress'), '1 of 3');
      expect(textOf(tester, 'setup-title'), 'Add a photo');
      expect(find.byKey(const Key('setup-back')), findsNothing);
      expect(textOf(tester, 'avatar-initials'), 'DL');

      await tap(tester, 'setup-next');
      expect(textOf(tester, 'setup-title'), 'Where do you go out?');
      await tap(tester, 'setup-back');
      expect(textOf(tester, 'setup-title'), 'Add a photo');

      await tap(tester, 'setup-skip');
      await tap(tester, 'setup-skip');
      expect(textOf(tester, 'setup-progress'), '3 of 3');
      expect(textOf(tester, 'setup-title'), "You're all set");
      for (final tip in ['setup-tip-book', 'setup-tip-door', 'setup-tip-profile']) {
        expect(find.byKey(Key(tip)), findsOneWidget);
      }
      expect(find.byKey(const Key('setup-skip')), findsNothing);
      expect(writes(), isEmpty, reason: 'skipping saves nothing');
    });

    testWidgets('the phone\'s own back button goes back a step; on the first step it is left to the phone', (tester) async {
      await open(tester);
      expect(await tester.binding.handlePopRoute(), isFalse);
      await tap(tester, 'setup-next');
      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pump();
      expect(textOf(tester, 'setup-title'), 'Add a photo');
    });

    testWidgets('with the crop screen open, back closes it and stays on the same step', (tester) async {
      await open(tester);
      await tap(tester, 'setup-next');
      await tap(tester, 'setup-back');
      await tap(tester, 'setup-choose-photo');
      await settleCalls(tester);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const Key('crop-use')), findsOneWidget);
      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('crop-use')), findsNothing);
      expect(textOf(tester, 'setup-title'), 'Add a photo');
      expect(site.storageOf('upload'), isEmpty);
    });

    testWidgets('finishing goes home, remembers it on this phone and marks the account', (tester) async {
      await open(tester);
      await tap(tester, 'setup-skip');
      await tap(tester, 'setup-skip');
      expect(steps.due(site.client.auth.currentUser), isTrue);
      await tap(tester, 'setup-finish');
      expect(find.byKey(const Key('home')), findsOneWidget);
      expect(steps.due(site.client.auth.currentUser), isFalse);
      expect(site.accountUpdates.single['data'], {setupDoneKey: true});
    });

    testWidgets('still goes home, and does not come back, when the mark cannot be saved', (tester) async {
      site.failAccountUpdates = true;
      await open(tester);
      await tap(tester, 'setup-skip');
      await tap(tester, 'setup-skip');
      await tap(tester, 'setup-finish');
      expect(find.byKey(const Key('home')), findsOneWidget);
      expect(steps.due(site.client.auth.currentUser), isFalse);
      expect(tester.takeException(), isNull);
    });
  });

  group('the city', () {
    testWidgets('is saved on the person\'s own profile, without the spaces around it', (tester) async {
      await open(tester);
      await tap(tester, 'setup-next');
      await tester.enterText(find.byKey(const Key('setup-city')), '  Toronto  ');
      await tap(tester, 'setup-next');
      expect(writes().single.body, {'city': 'Toronto'});
      expect(writes().single.query['id'], 'eq.u1');
      expect(textOf(tester, 'setup-title'), "You're all set");
    });

    testWidgets('left empty, or left as it was, nothing is written', (tester) async {
      await open(tester);
      await tap(tester, 'setup-next');
      await tap(tester, 'setup-next');
      expect(textOf(tester, 'setup-title'), "You're all set");
      expect(writes(), isEmpty);
    });

    testWidgets('one already saved is shown, and not written again', (tester) async {
      site.tables['profiles'] = [
        {'id': 'u1', 'name': 'Dana Lee', 'city': 'Ottawa', 'avatar_url': null}
      ];
      await open(tester);
      await tap(tester, 'setup-next');
      expect(tester.widget<TextField>(find.byKey(const Key('setup-city'))).controller!.text, 'Ottawa');
      await tap(tester, 'setup-next');
      expect(writes(), isEmpty);
    });

    testWidgets('when it cannot be saved the person is told, stays, and can skip', (tester) async {
      site.tableErrors['PATCH profiles'] = (status: 500, body: {'message': 'failed'});
      await open(tester);
      await tap(tester, 'setup-next');
      await tester.enterText(find.byKey(const Key('setup-city')), 'Toronto');
      await tap(tester, 'setup-next');
      expect(textOf(tester, 'setup-step-problem'), 'We could not save your city. Try again, or skip it for now.');
      expect(textOf(tester, 'setup-title'), 'Where do you go out?');
      await tap(tester, 'setup-skip');
      expect(textOf(tester, 'setup-title'), "You're all set");
      expect(find.byKey(const Key('setup-step-problem')), findsNothing);
    });
  });

  group('the photo', () {
    testWidgets('is cropped, uploaded to the person\'s own folder as a JPEG, and put on the profile and the account', (tester) async {
      await open(tester);
      await choosePhoto(tester);
      final upload = site.storageOf('upload').single;
      expect(upload.path, startsWith('media/profiles/users/u1/avatar_'));
      expect(upload.path, endsWith('.jpg'));
      expect(upload.body, contains('image/jpeg'));
      final url = (writes().single.body! as Map)['avatar_url'] as String;
      expect(url, 'https://site.test/storage/v1/object/public/${upload.path}');
      expect(site.accountUpdates.single['data'], {'avatar_url': url});
      expect(site.storageOf('remove'), isEmpty);
      expect(find.text('Choose another photo'), findsOneWidget);
    });

    testWidgets('replacing a picture uploaded before deletes the old file afterwards', (tester) async {
      site.tables['profiles'] = [
        {'id': 'u1', 'name': 'Dana Lee', 'city': null, 'avatar_url': oldPhoto}
      ];
      await open(tester);
      await choosePhoto(tester);
      expect(site.storageOf('remove').single.paths, ['profiles/users/u1/avatar_1.jpg']);
    });

    testWidgets('a failed upload says so and keeps the old picture', (tester) async {
      site.tables['profiles'] = [
        {'id': 'u1', 'name': 'Dana Lee', 'city': null, 'avatar_url': oldPhoto}
      ];
      site.failUploads = true;
      await open(tester);
      await choosePhoto(tester);
      expect(textOf(tester, 'setup-step-problem'), 'We could not save your photo. Check your connection and try again.');
      expect(writes(), isEmpty);
      expect(site.storageOf('remove'), isEmpty);
    });

    testWidgets('picking nothing changes nothing', (tester) async {
      picked = null;
      await open(tester);
      await tap(tester, 'setup-choose-photo');
      expect(find.byKey(const Key('crop-use')), findsNothing);
      expect(site.storageOf('upload'), isEmpty);
    });
  });

  testWidgets('a save that changes no row (the profile is not there) counts as a failure, for the city and the photo', (tester) async {
    site.tableErrors['PATCH profiles'] = (status: 200, body: <Object>[]);
    await open(tester);
    await choosePhoto(tester);
    expect(textOf(tester, 'setup-step-problem'), 'We could not save your photo. Check your connection and try again.');
    expect(site.accountUpdates, isEmpty);
    await tap(tester, 'setup-next');
    await tester.enterText(find.byKey(const Key('setup-city')), 'Toronto');
    await tap(tester, 'setup-next');
    expect(textOf(tester, 'setup-step-problem'), 'We could not save your city. Try again, or skip it for now.');
    expect(textOf(tester, 'setup-title'), 'Where do you go out?');
  });

  testWidgets('the steps still work when the profile cannot be read', (tester) async {
    site.tableErrors['GET profiles'] = (status: 500, body: {'message': 'failed'});
    await open(tester);
    expect(textOf(tester, 'setup-title'), 'Add a photo');
    await tap(tester, 'setup-next');
    await tester.enterText(find.byKey(const Key('setup-city')), 'Toronto');
    await tap(tester, 'setup-next');
    expect(writes().single.body, {'city': 'Toronto'});
  });
}
