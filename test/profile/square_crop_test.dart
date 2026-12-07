import 'dart:ui';

import 'package:bottles_up_user/features/profile/logic/square_crop.dart';
import 'package:bottles_up_user/features/profile/widgets/profile_avatar.dart';
import 'package:bottles_up_user/site/services/avatar_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('the square inside the frame', () {
    const wide = Size(200, 100);
    const tall = Size(100, 300);

    test('opens on the middle of the picture, wide or tall', () {
      expect(centredOffset(image: wide, frame: 300), const Offset(-150, 0));
      expect(centredOffset(image: tall, frame: 300), const Offset(0, -300));
      expect(squareCrop(image: wide, frame: 300, scale: 1, offset: const Offset(-150, 0)), const Rect.fromLTWH(50, 0, 100, 100));
      expect(squareCrop(image: tall, frame: 300, scale: 1, offset: const Offset(0, -300)), const Rect.fromLTWH(0, 100, 100, 100));
    });

    test('follows where the picture was moved and how far it was enlarged', () {
      // Frame 300, picture 200x100 laid out 3 times larger. Enlarged twice and moved so the frame starts at (450, 150) of the enlarged picture.
      expect(squareCrop(image: wide, frame: 300, scale: 2, offset: const Offset(-450, -150)), const Rect.fromLTWH(75, 25, 50, 50));
    });

    test('never reaches outside the picture', () {
      expect(squareCrop(image: wide, frame: 300, scale: 1, offset: const Offset(500, 500)), const Rect.fromLTWH(0, 0, 100, 100));
      expect(squareCrop(image: wide, frame: 300, scale: 1, offset: const Offset(-5000, -5000)), const Rect.fromLTWH(100, 0, 100, 100));
      expect(squareCrop(image: wide, frame: 300, scale: 0.5, offset: Offset.zero), const Rect.fromLTWH(0, 0, 100, 100));
    });
  });

  group('initials', () {
    test('come from the first two words of a name, or of an e-mail address', () {
      expect(initialsOf('Dana Lee'), 'DL');
      expect(initialsOf('  dana   lee smith '), 'DL');
      expect(initialsOf('Dana'), 'D');
      expect(initialsOf('dana.lee@example.com'), 'DL');
      expect(initialsOf('dana@example.com'), 'D');
      expect(initialsOf(''), '?');
      expect(initialsOf(null), '?');
    });
  });

  group('which old picture may be deleted', () {
    const base = 'https://x.supabase.co/storage/v1/object/public';

    test('only one this person uploaded', () {
      expect(ownAvatarPath('$base/media/profiles/users/u1/avatar_1.jpg', 'u1'), 'profiles/users/u1/avatar_1.jpg');
      expect(ownAvatarPath('$base/media/profiles/users/u2/avatar_1.jpg', 'u1'), isNull);
      expect(ownAvatarPath('$base/media/profiles/users/u1/', 'u1'), isNull);
      expect(ownAvatarPath('$base/media/events/poster.jpg', 'u1'), isNull);
      expect(ownAvatarPath('$base/other/profiles/users/u1/a.jpg', 'u1'), isNull);
      expect(ownAvatarPath('https://lh3.googleusercontent.com/a/photo', 'u1'), isNull);
      expect(ownAvatarPath(null, 'u1'), isNull);
      expect(ownAvatarPath('not an address %', 'u1'), isNull);
    });
  });
}
