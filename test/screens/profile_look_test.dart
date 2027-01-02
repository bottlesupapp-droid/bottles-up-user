import 'dart:convert';
import 'dart:typed_data';

import 'package:bottles_up_user/features/profile/widgets/choose_photo.dart';
import 'package:bottles_up_user/features/social/widgets/social_entry_card.dart';
import 'package:bottles_up_user/site/services/social_profiles_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_website.dart';
import '../support/pump_site.dart' show settleCalls;
import '../support/pump_social.dart';
import '../support/website_files.dart';

/// A one-pixel picture.
final Uint8List picture = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');

const oldBanner = 'https://site.test/storage/v1/object/public/media/profiles/users/u1/cover_1.png';

void main() {
  late FakeWebsite site;

  setUp(() => site = FakeWebsite());

  Map<String, dynamic> me({String? status, String? cover, bool takesLook = true}) => profileRow(
        id: 'me',
        handle: 'dana',
        city: 'Toronto',
        privacy: 'private',
        mine: true,
        cover: cover,
        extra: takesLook ? {'status_line': status} : const {},
      );

  Future<void> edit(WidgetTester tester, Map<String, dynamic> mine, {Uint8List? picked}) async {
    await site.signIn();
    site.rpcs['save_my_profile'] = (_) => ok({'id': 'me'});
    site.rpcs['profile_save_personal'] = (_) => ok(mine);
    site.rpcs['profile_set_look'] = (_) => ok(mine);
    site.rpcs['handle_available'] = (_) => ok(true);
    final router = await openSocial(tester, site, '/', home: const SocialEntryCard(), mine: [mine], overrides: [pickPhotoProvider.overrideWithValue(() async => picked)]);
    router.push('/me/setup');
    await tester.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(Key(key)));
    await tester.tap(find.byKey(Key(key)));
    await tester.pump();
    await settleCalls(tester);
  }

  testWidgets('a status is saved with the profile', (tester) async {
    await edit(tester, me());
    await tester.ensureVisible(find.byKey(const Key('status-field')));
    await tester.enterText(find.byKey(const Key('status-field')), '  Out this weekend ');
    await tapKey(tester, 'save-profile');
    expect(site.forRpc('profile_set_look').single.body, {'p_actor': 'me', 'p_status_line': 'Out this weekend', 'p_cover_url': null, 'p_show_links': null});
    expect(site.storageRequests, isEmpty);
  });

  testWidgets('social links can be hidden from others', (tester) async {
    await edit(tester, me());
    await tapKey(tester, 'links-tile');
    await tapKey(tester, 'links-public');
    expect(find.text('Hidden. Only you see them.'), findsOneWidget);
    await tapKey(tester, 'save-profile');
    expect(site.forRpc('profile_set_look').single.body, {'p_actor': 'me', 'p_status_line': null, 'p_cover_url': null, 'p_show_links': false});
  });

  testWidgets('nothing about the look is sent when neither changed', (tester) async {
    await edit(tester, me(status: 'Out this weekend', cover: oldBanner));
    await tapKey(tester, 'save-profile');
    expect(site.forRpc('profile_set_look'), isEmpty);
    expect(site.storageRequests, isEmpty);
  });

  testWidgets('a new banner is uploaded to the person\'s own folder, saved, and the old one removed', (tester) async {
    await edit(tester, me(cover: oldBanner), picked: picture);
    await tapKey(tester, 'banner-pick');
    expect(find.byKey(const Key('banner-picked')), findsOneWidget);
    await tapKey(tester, 'save-profile');
    final upload = site.storageRequests.firstWhere((r) => r.action == 'upload');
    expect(upload.path, startsWith('media/profiles/users/u1/cover_'));
    expect(upload.path, endsWith('.png'));
    final body = site.forRpc('profile_set_look').single.body;
    expect(body['p_cover_url'], contains('/storage/v1/object/public/media/profiles/users/u1/cover_'));
    expect(body['p_status_line'], isNull, reason: 'the status was not touched');
    expect(site.storageRequests.where((r) => r.action == 'remove').single.paths, ['profiles/users/u1/cover_1.png']);
  });

  testWidgets('removing the banner sends an empty address and deletes the file', (tester) async {
    await edit(tester, me(cover: oldBanner));
    await tapKey(tester, 'banner-remove');
    await tapKey(tester, 'save-profile');
    expect(site.forRpc('profile_set_look').single.body['p_cover_url'], '');
    expect(site.storageRequests.single.paths, ['profiles/users/u1/cover_1.png']);
  });

  testWidgets('if the website refuses, the uploaded picture is taken away again and the old banner stays', (tester) async {
    await edit(tester, me(cover: oldBanner), picked: picture);
    site.rpcs['profile_set_look'] = (_) => raised('That text goes against our community rules.');
    await tapKey(tester, 'banner-pick');
    await tapKey(tester, 'save-profile');
    expect(find.text('That text goes against our community rules.'), findsOneWidget);
    final removed = site.storageRequests.where((r) => r.action == 'remove').single.paths.single;
    expect(removed, startsWith('profiles/users/u1/cover_'));
    expect(removed, isNot('profiles/users/u1/cover_1.png'));
  });

  testWidgets('a website that does not take a status or banner yet: neither is offered', (tester) async {
    await edit(tester, me(takesLook: false));
    expect(find.byKey(const Key('status-field')), findsNothing);
    expect(find.byKey(const Key('banner-pick')), findsNothing);
  });

  testWidgets('the status shows on the profile', (tester) async {
    site.rpcs['profile_get'] = (_) => ok(me(status: 'Out this weekend'));
    await openSocial(tester, site, '/u/dana');
    expect(find.byKey(const Key('profile-status')), findsOneWidget);
    expect(find.text('Out this weekend'), findsOneWidget);
  });

  group('against the website', skip: websiteIsHere ? null : websiteMissing, () {
    test('the function takes what the app sends and profile_card answers the status', () async {
      final fake = FakeWebsite();
      fake.rpcs['profile_set_look'] = (_) => ok(me(status: 'x'));
      await SocialProfilesService(fake.client).setLook(profileId: 'me', statusLine: 'x', coverUrl: '');
      expect(sqlFunctionParams('profile_set_look').toSet(), fake.rpcRequests.single.body.keys.toSet());
      expect(migrationCode('profile_look'), contains("'status_line', p.status_line"));
    });
  });
}
