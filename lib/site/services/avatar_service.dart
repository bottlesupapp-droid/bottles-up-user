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
}
