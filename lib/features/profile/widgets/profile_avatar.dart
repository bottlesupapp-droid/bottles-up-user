import 'package:flutter/material.dart';

/// Up to two first letters of a name (or of an e-mail address, when there is no name).
String initialsOf(String? nameOrEmail) {
  final words = (nameOrEmail ?? '').split('@').first.split(RegExp(r'[\s._-]+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return '?';
  return words.take(2).map((w) => w.characters.first.toUpperCase()).join();
}

/// A person's own picture in a circle, or their initials when they have none. The initials are drawn here: a name or an e-mail address is never sent anywhere to make a picture.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key, required this.url, required this.name, this.size = 100});

  final String? url;
  final String? name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final letters = Container(
      color: scheme.surfaceContainerHighest,
      alignment: Alignment.center,
      child: Text(initialsOf(name), key: const Key('avatar-initials'), style: TextStyle(fontSize: size * 0.36, fontWeight: FontWeight.w700, color: scheme.onSurfaceVariant)),
    );
    final picture = url;
    return ClipOval(
      child: SizedBox(
        width: size,
        height: size,
        child: picture == null || picture.isEmpty ? letters : Image.network(picture, fit: BoxFit.cover, errorBuilder: (_, __, ___) => letters),
      ),
    );
  }
}
