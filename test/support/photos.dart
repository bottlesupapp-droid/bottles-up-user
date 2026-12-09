import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// A made-up photo whose left half is red and right half blue, so a test can tell which part was kept.
Uint8List halves({int width = 200, int height = 100}) {
  final picture = img.Image(width: width, height: height);
  for (final pixel in picture) {
    pixel.setRgb(pixel.x < width / 2 ? 255 : 0, 0, pixel.x < width / 2 ? 0 : 255);
  }
  return img.encodePng(picture);
}

/// 'red', 'blue' or 'other' at a point of a decoded photo.
String colourAt(img.Image picture, int x, int y) {
  final p = picture.getPixel(x, y);
  if (p.r > 200 && p.b < 60) return 'red';
  if (p.b > 200 && p.r < 60) return 'blue';
  return 'other';
}
