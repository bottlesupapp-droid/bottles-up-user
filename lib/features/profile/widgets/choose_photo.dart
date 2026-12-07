import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../screens/photo_crop_screen.dart';

/// Lets the person pick one photo from their phone (the app reads only that one). Null when they pick none. Replaced in tests.
final pickPhotoProvider = Provider<Future<Uint8List?> Function()>((ref) => () async {
      final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 2048, maxHeight: 2048, imageQuality: 90);
      return file?.readAsBytes();
    });

/// Picks a photo and has the person place the square on it. Null when they back out of either.
Future<Uint8List?> chooseSquarePhoto(BuildContext context, WidgetRef ref) async {
  final picked = await ref.read(pickPhotoProvider)();
  if (picked == null || !context.mounted) return null;
  return Navigator.of(context).push<Uint8List>(MaterialPageRoute(builder: (_) => PhotoCropScreen(bytes: picked)));
}
