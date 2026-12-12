import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

// The app icon is the orange bottle popping, with its sparks, on black (`assets/brand/app_icon.png`, the same picture the splash shows). These read the
// icon files the stores and the phone use, so one left behind at the old picture (a dark grey square with a flying cork), a wrong size, or an iOS icon with
// transparency (Apple refuses those) is caught here.

const iosIcons = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
const androidSizes = {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192};

/// Width, height and the PNG colour type (2 is RGB, 6 is RGB with transparency) from the file's header.
({int width, int height, int colorType}) header(File f) {
  final b = f.readAsBytesSync();
  final d = ByteData.sublistView(b);
  expect(b.sublist(1, 4), utf8.encode('PNG'), reason: f.path);
  return (width: d.getUint32(16), height: d.getUint32(20), colorType: b[25]);
}

Future<({int width, int height, Uint8List rgba})> pixels(File f) async {
  final codec = await ui.instantiateImageCodec(f.readAsBytesSync());
  final image = (await codec.getNextFrame()).image;
  final data = (await image.toByteData())!;
  return (width: image.width, height: image.height, rgba: data.buffer.asUint8List());
}

void main() {
  test('every icon in the iOS icon set exists at its stated size and has no transparency', () {
    final set = jsonDecode(File('$iosIcons/Contents.json').readAsStringSync()) as Map<String, dynamic>;
    final images = (set['images'] as List).cast<Map<String, dynamic>>();
    expect(images, isNotEmpty);
    for (final i in images) {
      final pt = double.parse((i['size'] as String).split('x').first);
      final scale = int.parse((i['scale'] as String).replaceAll('x', ''));
      final h = header(File('$iosIcons/${i['filename']}'));
      expect((h.width, h.height), ((pt * scale).round(), (pt * scale).round()), reason: i['filename'] as String);
      expect(h.colorType, 2, reason: '${i['filename']} must be RGB without transparency');
    }
    expect(images.any((i) => i['idiom'] == 'ios-marketing' && i['size'] == '1024x1024'), isTrue);
  });

  test('every Android icon exists at its density\'s size, under both names the app uses', () {
    for (final e in androidSizes.entries) {
      for (final name in ['ic_launcher', 'launcher_icon']) {
        final h = header(File('android/app/src/main/res/mipmap-${e.key}/$name.png'));
        expect((h.width, h.height), (e.value, e.value), reason: '${e.key} $name');
      }
    }
    expect(File('android/app/src/main/AndroidManifest.xml').readAsStringSync(), contains('android:icon="@mipmap/launcher_icon"'));
  });

  test('the icon source is the picture the icons are made from, and the icon tool is pointed at it', () {
    final h = header(File('assets/brand/app_icon.png'));
    expect(h.width, h.height);
    expect(h.width, greaterThanOrEqualTo(1024));
    expect(File('pubspec.yaml').readAsStringSync(), contains('image_path: "assets/brand/app_icon.png"'));
  });

  testWidgets('the biggest iOS icon and the biggest Android icon are the bottle on black', (tester) async {
    for (final path in ['$iosIcons/Icon-App-1024x1024@1x.png', 'android/app/src/main/res/mipmap-xxxhdpi/launcher_icon.png']) {
      final p = (await tester.runAsync(() => pixels(File(path))))!;
      int at(int x, int y, int c) => p.rgba[(y * p.width + x) * 4 + c];
      // Black in the four corners (the old icon was dark grey there).
      for (final (x, y) in [(0, 0), (p.width - 1, 0), (0, p.height - 1), (p.width - 1, p.height - 1)]) {
        expect([at(x, y, 0), at(x, y, 1), at(x, y, 2)].every((v) => v < 8), isTrue, reason: '$path corner $x,$y');
      }
      // Orange somewhere in the middle: the bottle and its sparks cover a good part of the picture.
      var orange = 0;
      for (var y = 0; y < p.height; y++) {
        for (var x = 0; x < p.width; x++) {
          final r = at(x, y, 0), g = at(x, y, 1), b = at(x, y, 2);
          if (r > 200 && g > 70 && g < 200 && b < 90) orange++;
        }
      }
      expect(orange / (p.width * p.height), greaterThan(0.04), reason: path);
    }
  });
}
