import 'dart:typed_data';

import 'package:bottles_up_user/features/profile/screens/photo_crop_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import '../support/photos.dart';
import '../support/pump_site.dart';

// "Move and scale": what comes back is the square that was in the frame, as a small JPEG.
void main() {
  Uint8List? result;
  var closed = false;

  Future<void> open(WidgetTester tester, Uint8List bytes) async {
    result = null;
    closed = false;
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            result = await Navigator.of(context).push<Uint8List>(MaterialPageRoute(builder: (_) => PhotoCropScreen(bytes: bytes)));
            closed = true;
          },
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pump();
    await settleCalls(tester);
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<img.Image> use(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('crop-use')));
    await settleCalls(tester);
    await settleCalls(tester);
    await tester.pump(const Duration(milliseconds: 400));
    expect(closed, isTrue);
    return img.decodeJpg(result!)!;
  }

  testWidgets('keeps the middle of the picture, as a square no bigger than the original', (tester) async {
    await open(tester, halves());
    final out = await use(tester);
    expect([out.width, out.height], [100, 100]);
    expect(colourAt(out, 10, 50), 'red');
    expect(colourAt(out, 90, 50), 'blue');
  });

  testWidgets('keeps what the person moved into the frame', (tester) async {
    await open(tester, halves());
    // Drag the picture to the right, as far as it goes: the left end comes into the frame.
    await tester.drag(find.byKey(const Key('crop-viewer')), const Offset(600, 0));
    await tester.pumpAndSettle();
    final out = await use(tester);
    expect(colourAt(out, 10, 50), 'red');
    expect(colourAt(out, 90, 50), 'red');
  });

  testWidgets('a large photo is brought down to 512 pixels', (tester) async {
    await open(tester, halves(width: 1200, height: 900));
    final out = await use(tester);
    expect([out.width, out.height], [profilePhotoSide, profilePhotoSide]);
  });

  testWidgets('the frame is square and fits the screen', (tester) async {
    await open(tester, halves());
    final size = tester.getSize(find.byKey(const Key('crop-frame')));
    expect(size.width, size.height);
    expect(size.width, 400 - 32);
  });

  testWidgets('going back gives nothing', (tester) async {
    await open(tester, halves());
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(closed, isTrue);
    expect(result, isNull);
  });

  testWidgets('a file that is not a picture says so', (tester) async {
    await open(tester, Uint8List.fromList([1, 2, 3, 4]));
    expect(find.byKey(const Key('crop-unreadable')), findsOneWidget);
    expect(find.byKey(const Key('crop-use')), findsNothing);
  });
}
