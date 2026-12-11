import 'package:bottles_up_user/features/profile/screens/edit_profile_screen.dart';
import 'package:bottles_up_user/features/profile/widgets/choose_photo.dart';
import 'package:bottles_up_user/site/providers/site_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/fake_website.dart';
import '../support/photos.dart';
import '../support/pump_site.dart';

// Account details: the photo can be changed or removed, the city is kept, and nothing is lost when something fails.
void main() {
  late FakeWebsite site;

  const oldPhoto = 'https://site.test/storage/v1/object/public/media/profiles/users/u1/avatar_1.jpg';

  void profile({String? photo = oldPhoto, String? city = 'Ottawa', String? email}) {
    site.tables['profiles'] = [
      {'id': 'u1', 'name': 'Dana Lee', 'email': email, 'phone_number': '+14165550100', 'date_of_birth': '1995-03-04', 'avatar_url': photo, 'city': city}
    ];
  }

  setUp(() async {
    site = FakeWebsite();
    profile();
    await site.signIn(metadata: {'name': 'Dana Lee'});
  });

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (context, _) => Scaffold(body: TextButton(onPressed: () => context.push('/edit'), child: const Text('open')))),
      GoRoute(path: '/edit', builder: (_, __) => const EditProfileScreen()),
    ]);
    await tester.pumpWidget(ProviderScope(
      overrides: [siteClientProvider.overrideWithValue(site.client), pickPhotoProvider.overrideWithValue(() async => halves())],
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await settleCalls(tester);
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await settleCalls(tester);
    await settleCalls(tester);
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.text('Save'));
    await settle(tester);
  }

  Future<void> choosePhoto(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('edit-choose-photo')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('crop-use')));
    await settle(tester);
  }

  /// What was sent to `profiles` to save: the update, or, when the person had no row yet, the insert that follows it.
  List<TableRequest> writes() => site.forTable('profiles').where((r) => r.method == 'PATCH' || r.method == 'POST').toList();

  Map<String, dynamic> written() => Map<String, dynamic>.from(writes().last.body! as Map);

  testWidgets('shows the saved city, and saving keeps it with the photo and phone', (tester) async {
    await open(tester);
    expect(tester.widget<TextFormField>(find.byKey(const Key('edit-city'))).controller!.text, 'Ottawa');
    await save(tester);
    expect(written(), containsPair('city', 'Ottawa'));
    expect(written(), containsPair('avatar_url', oldPhoto));
    expect(written(), containsPair('phone_number', '+14165550100'));
    expect(site.storageOf('upload'), isEmpty);
    expect(site.storageOf('remove'), isEmpty);
  });

  testWidgets('a changed city is saved, and a cleared one is cleared', (tester) async {
    await open(tester);
    await tester.enterText(find.byKey(const Key('edit-city')), '  Toronto ');
    await save(tester);
    expect(written()['city'], 'Toronto');

    site.tableRequests.clear();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await settleCalls(tester);
    await tester.enterText(find.byKey(const Key('edit-city')), '');
    await save(tester);
    expect(written().containsKey('city'), isTrue);
    expect(written()['city'], isNull);
  });

  testWidgets('a new photo is cropped first and uploaded only on Save; then the old file is deleted', (tester) async {
    await open(tester);
    await choosePhoto(tester);
    expect(find.byKey(const Key('edit-new-photo')), findsOneWidget);
    expect(site.storageOf('upload'), isEmpty);
    await save(tester);
    final upload = site.storageOf('upload').single;
    final url = 'https://site.test/storage/v1/object/public/${upload.path}';
    expect(written()['avatar_url'], url);
    expect(site.accountUpdates.single['data'], {'name': 'Dana Lee', 'avatar_url': url});
    expect(site.storageOf('remove').single.paths, ['profiles/users/u1/avatar_1.jpg']);
    expect(find.text('open'), findsOneWidget, reason: 'the screen closed');
  });

  testWidgets('Remove photo shows initials, saves no photo and deletes the file', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const Key('edit-remove-photo')));
    await tester.pump();
    expect(find.byKey(const Key('avatar-initials')), findsOneWidget);
    expect(find.byKey(const Key('edit-remove-photo')), findsNothing);
    expect(site.storageOf('remove'), isEmpty, reason: 'nothing happens until Save');
    await save(tester);
    expect(written().containsKey('avatar_url'), isTrue);
    expect(written()['avatar_url'], isNull);
    expect(site.accountUpdates.single['data'], {'name': 'Dana Lee', 'avatar_url': null});
    expect(site.storageOf('remove').single.paths, ['profiles/users/u1/avatar_1.jpg']);
  });

  testWidgets('a picture that came with the sign-in is replaced without deleting anything', (tester) async {
    profile(photo: 'https://lh3.googleusercontent.com/a/photo');
    await open(tester);
    await choosePhoto(tester);
    await save(tester);
    expect(written()['avatar_url'], startsWith('https://site.test/storage/'));
    expect(site.storageOf('remove'), isEmpty);
  });

  testWidgets('a failed upload saves nothing and keeps the old picture', (tester) async {
    site.failUploads = true;
    await open(tester);
    await choosePhoto(tester);
    await save(tester);
    expect(find.text('We could not save your profile. Check your connection and try again.'), findsOneWidget);
    expect(writes(), isEmpty);
    expect(site.storageOf('remove'), isEmpty);
  });

  testWidgets('when the profile cannot be written the old picture is kept and the new file is not left behind', (tester) async {
    site.tableErrors['PATCH profiles'] = (status: 500, body: {'message': 'failed'});
    await open(tester);
    await choosePhoto(tester);
    await save(tester);
    final upload = site.storageOf('upload').single;
    expect(site.storageOf('remove').single.paths, [upload.path!.replaceFirst('media/', '')], reason: 'only the file just uploaded goes, nothing points at it');
    expect(site.storageOf('remove').single.paths, isNot(contains('profiles/users/u1/avatar_1.jpg')), reason: 'the old picture is still in use');
    expect(find.text('We could not save your profile. Check your connection and try again.'), findsOneWidget);
  });

  testWidgets('a person who already has an e-mail can change the photo (the database refuses an insert with no e-mail, so the row is updated)', (tester) async {
    profile(email: 'dana@example.com');
    await open(tester);
    await choosePhoto(tester);
    await save(tester);
    final upload = site.storageOf('upload').single;
    expect(writes().single.method, 'PATCH');
    expect(site.forTable('profiles').where((r) => r.method == 'POST'), isEmpty);
    expect(written()['avatar_url'], 'https://site.test/storage/v1/object/public/${upload.path}');
    expect(written().containsKey('email'), isFalse, reason: 'the e-mail on the profile is never replaced from here');
    expect(site.storageOf('remove').single.paths, ['profiles/users/u1/avatar_1.jpg'], reason: 'the old picture goes once the new one is in use');
    expect(find.text('open'), findsOneWidget, reason: 'the screen closed');
  });

  testWidgets('when the profile was saved but the sign-in could not be updated, the new picture stays: the profile uses it', (tester) async {
    site.failAccountUpdates = true;
    await open(tester);
    await choosePhoto(tester);
    await save(tester);
    expect(writes(), isNotEmpty);
    expect(site.storageOf('remove'), isEmpty);
    expect(find.text('We could not save your profile. Check your connection and try again.'), findsOneWidget);
  });

  testWidgets('when the profile cannot be read, saving does not wipe the city, phone or photo', (tester) async {
    site.tableErrors['GET profiles'] = (status: 500, body: {'message': 'failed'});
    await open(tester);
    await tester.tap(find.byKey(const Key('dob-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2000'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('15'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await save(tester);
    expect(written().keys, isNot(contains('city')));
    expect(written().keys, isNot(contains('phone_number')));
    expect(written().keys, isNot(contains('avatar_url')));
    expect(written()['name'], 'Dana Lee');
  });
}
