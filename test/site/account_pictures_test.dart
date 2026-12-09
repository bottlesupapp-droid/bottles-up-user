import 'package:bottles_up_user/site/services/account_service.dart';
import 'package:bottles_up_user/site/site_error.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_website.dart';

// Deleting an account must take the profile picture with it. The picture is a file in the public `media` bucket; the website's `delete-account` function removes the sign-in, the
// profile row and the social files, but not that one, and only its owner may remove it, so the app does it first (while the person is still signed in).
void main() {
  late FakeWebsite site;

  const base = 'https://site.test/storage/v1/object/public/media';
  const folder = 'profiles/users/u1';

  setUp(() {
    site = FakeWebsite();
    site.functions['delete-account'] = (_) => (status: 200, body: {'success': true});
  });

  test('every picture in the person\'s own folder is removed, and before the account is asked to go', () async {
    await site.signIn(metadata: {'avatar_url': '$base/$folder/avatar_2.jpg'});
    site.mediaFolders[folder] = ['avatar_1.jpg', 'avatar_2.jpg'];
    var removedBeforeTheAccountWentAway = false;
    site.functions['delete-account'] = (_) {
      removedBeforeTheAccountWentAway = site.storageOf('remove').isNotEmpty;
      return (status: 200, body: {'success': true});
    };
    await AccountService(site.client).deleteAccount();
    expect(removedBeforeTheAccountWentAway, isTrue);
    expect(site.storageOf('list').single.path, folder);
    expect(site.storageOf('remove').single.paths, unorderedEquals(['$folder/avatar_1.jpg', '$folder/avatar_2.jpg']));
    expect(site.forFunction('delete-account'), hasLength(1));
  });

  test('a folder inside it is not a picture and is never asked for', () async {
    await site.signIn();
    site.mediaFolders[folder] = ['avatar_1.jpg', 'old/'];
    await AccountService(site.client).deleteAccount();
    expect(site.storageOf('remove').single.paths, ['$folder/avatar_1.jpg']);
  });

  test('when storage will not list the folder, the pictures the profile and the sign-in point at are removed instead', () async {
    await site.signIn(metadata: {'avatar_url': '$base/$folder/avatar_2.jpg'});
    site.tables['profiles'] = [
      {'avatar_url': '$base/$folder/avatar_3.jpg'}
    ];
    site.refuseListing = true;
    await AccountService(site.client).deleteAccount();
    expect(site.storageOf('remove').single.paths, unorderedEquals(['$folder/avatar_2.jpg', '$folder/avatar_3.jpg']));
    expect(site.forFunction('delete-account'), hasLength(1));
  });

  test('the same file is asked for once, whichever way it was found', () async {
    await site.signIn(metadata: {'avatar_url': '$base/$folder/avatar_2.jpg'});
    site.tables['profiles'] = [
      {'avatar_url': '$base/$folder/avatar_2.jpg'}
    ];
    site.mediaFolders[folder] = ['avatar_2.jpg'];
    await AccountService(site.client).deleteAccount();
    expect(site.storageOf('remove').single.paths, ['$folder/avatar_2.jpg']);
  });

  test('a picture that came with a Google sign-in, or lives in someone else\'s folder, is never removed', () async {
    await site.signIn(metadata: {'avatar_url': 'https://lh3.googleusercontent.com/a/photo'});
    site.tables['profiles'] = [
      {'avatar_url': '$base/profiles/users/u2/avatar_1.jpg'}
    ];
    await AccountService(site.client).deleteAccount();
    expect(site.storageOf('remove'), isEmpty);
    expect(site.forFunction('delete-account'), hasLength(1), reason: 'the account is still deleted');
  });

  test('a person with no picture asks storage to remove nothing', () async {
    await site.signIn();
    await AccountService(site.client).deleteAccount();
    expect(site.storageOf('remove'), isEmpty);
    expect(site.forFunction('delete-account'), hasLength(1));
  });

  test('a picture that cannot be removed never stops the account being deleted', () async {
    await site.signIn(metadata: {'avatar_url': '$base/$folder/avatar_2.jpg'});
    site.mediaFolders[folder] = ['avatar_2.jpg'];
    site.failRemovals = true;
    await AccountService(site.client).deleteAccount();
    expect(site.storageOf('remove'), hasLength(1), reason: 'it was tried');
    expect(site.forFunction('delete-account'), hasLength(1));
  });

  test('nobody signed in: storage is not asked anything', () async {
    await AccountService(site.client).deleteAccount();
    expect(site.storageRequests, isEmpty);
    expect(site.forFunction('delete-account'), hasLength(1));
  });

  test('when the website refuses to delete the account, the person is told in a plain sentence', () async {
    await site.signIn(metadata: {'avatar_url': '$base/$folder/avatar_2.jpg'});
    site.functions['delete-account'] = (_) => (status: 500, body: {'error': 'Failed to delete account'});
    await expectLater(AccountService(site.client).deleteAccount(), throwsA(isA<SiteException>()));
  });
}
