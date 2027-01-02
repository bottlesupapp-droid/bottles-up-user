import 'dart:typed_data';

import 'package:clock/clock.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../site_error.dart';

/// Where a person's own pictures are kept. The bucket is public: a profile picture is shown by its web address.
const String avatarBucket = 'media';

String avatarFolder(String userId) => 'profiles/users/$userId/';

/// The storage path of [url] when it is a picture this person uploaded; null for anything else (a Google account's picture, someone else's folder, no picture).
String? ownAvatarPath(String? url, String userId) {
  final segments = Uri.tryParse(url ?? '')?.pathSegments ?? const <String>[];
  final at = segments.indexOf(avatarBucket);
  if (at < 0) return null;
  final path = segments.sublist(at + 1).join('/');
  return path.startsWith(avatarFolder(userId)) && path.length > avatarFolder(userId).length ? path : null;
}

/// The signed-in person's profile picture.
class AvatarService {
  AvatarService(this._db);

  final SupabaseClient _db;

  String get _userId => _db.auth.currentUser!.id;

  /// Stores [jpeg] and answers the web address it is shown from. Nothing points at it yet.
  Future<String> upload(Uint8List jpeg) async {
    final path = '${avatarFolder(_userId)}avatar_${clock.now().millisecondsSinceEpoch}.jpg';
    await _db.storage.from(avatarBucket).uploadBinary(path, jpeg, fileOptions: const FileOptions(contentType: 'image/jpeg', cacheControl: '3600', upsert: true));
    return _db.storage.from(avatarBucket).getPublicUrl(path);
  }

  /// Stores [photo] as a banner and answers the web address it is shown from. It sits in the same folder as the profile pictures, so deleting the account removes it too.
  Future<String> uploadCover(Uint8List photo) async {
    // The picker answers JPEG for photos; a PNG chosen from the library stays a PNG.
    final png = photo.length > 4 && photo[0] == 0x89 && photo[1] == 0x50 && photo[2] == 0x4e && photo[3] == 0x47;
    final path = '${avatarFolder(_userId)}cover_${clock.now().millisecondsSinceEpoch}.${png ? 'png' : 'jpg'}';
    await _db.storage.from(avatarBucket).uploadBinary(path, photo, fileOptions: FileOptions(contentType: png ? 'image/png' : 'image/jpeg', cacheControl: '3600', upsert: true));
    return _db.storage.from(avatarBucket).getPublicUrl(path);
  }

  /// Points the profile and the account at [url].
  Future<void> use(String url) async {
    final saved = await _db.from('profiles').update({'avatar_url': url}).eq('id', _userId).select('id');
    if (saved.isEmpty) throw StateError('The profile could not be updated');
    await _db.auth.updateUser(UserAttributes(data: {'avatar_url': url}));
  }

  /// Deletes a picture this person uploaded earlier, once nothing points at it. A failure leaves an unused file behind and is not the person's problem.
  Future<void> discard(String? url) async {
    final path = ownAvatarPath(url, _userId);
    if (path == null) return;
    try {
      await _db.storage.from(avatarBucket).remove([path]);
    } catch (error) {
      logProblem('remove old photo', error);
    }
  }

  /// Deletes every picture this person has in the bucket, for when the whole account is deleted. The website's `delete-account` removes the sign-in, the profile row and the social
  /// files, but not these; the bucket is public, so a picture left behind stays open to anyone who has its address, and only its owner may remove it. So this must run BEFORE the
  /// account goes. The person's own folder is listed (that also finds a file an earlier failed save left behind); when storage will not list it, the pictures the profile and the
  /// sign-in point at are removed instead. Never throws: a picture that could not be removed must not stop an account being deleted.
  Future<void> discardAll() async {
    final user = _db.auth.currentUser;
    if (user == null) return;
    final folder = avatarFolder(user.id);
    final paths = <String>{};
    try {
      final files = await _db.storage.from(avatarBucket).list(path: folder.substring(0, folder.length - 1), searchOptions: const SearchOptions(limit: 1000));
      // A folder inside it has no id; nothing but plain files of this person's folder is ever asked for.
      for (final f in files) {
        if (f.id != null && f.name.isNotEmpty && !f.name.contains('/')) paths.add('$folder${f.name}');
      }
    } catch (error) {
      logProblem('list the photos', error);
    }
    final pointedAt = <Object?>[user.userMetadata?['avatar_url']];
    try {
      final row = await _db.from('profiles').select('avatar_url').eq('id', user.id).maybeSingle();
      pointedAt.add(row?['avatar_url']);
    } catch (error) {
      logProblem('read the photo address', error);
    }
    for (final url in pointedAt) {
      final path = ownAvatarPath(url is String ? url : null, user.id);
      if (path != null) paths.add(path);
    }
    if (paths.isEmpty) return;
    try {
      await _db.storage.from(avatarBucket).remove(paths.toList());
    } catch (error) {
      logProblem('remove the photos', error);
    }
  }
}
