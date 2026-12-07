import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

import '../logic/square_crop.dart';

/// The most a profile picture is wide and high, in pixels.
const int profilePhotoSide = 512;

/// "Move and scale": the person places a square over the photo they picked. Closes with that square as a JPEG, or with nothing when they go back.
class PhotoCropScreen extends StatefulWidget {
  const PhotoCropScreen({super.key, required this.bytes});

  final Uint8List bytes;

  @override
  State<PhotoCropScreen> createState() => _PhotoCropScreenState();
}

class _PhotoCropScreenState extends State<PhotoCropScreen> {
  ui.Image? _image;
  bool _unreadable = false;
  bool _working = false;
  TransformationController? _view;
  double _frame = 0;

  @override
  void initState() {
    super.initState();
    _decode();
  }

  @override
  void dispose() {
    _view?.dispose();
    _image?.dispose();
    super.dispose();
  }

  Future<void> _decode() async {
    try {
      final codec = await ui.instantiateImageCodec(widget.bytes);
      final frame = await codec.getNextFrame();
      codec.dispose();
      if (!mounted) return;
      setState(() => _image = frame.image);
    } catch (_) {
      if (mounted) setState(() => _unreadable = true);
    }
  }

  Size get _size => Size(_image!.width.toDouble(), _image!.height.toDouble());

  Future<void> _use() async {
    final image = _image;
    final view = _view;
    if (image == null || view == null || _working) return;
    setState(() => _working = true);
    final t = view.value.getTranslation();
    final from = squareCrop(image: _size, frame: _frame, scale: view.value.getMaxScaleOnAxis(), offset: Offset(t.x, t.y));
    final side = math.max(1, math.min(profilePhotoSide, from.width.round()));
    final to = Rect.fromLTWH(0, 0, side.toDouble(), side.toDouble());
    final recorder = ui.PictureRecorder();
    Canvas(recorder)
      // A see-through picture gets a white backing: a JPEG has no see-through.
      ..drawRect(to, Paint()..color = const Color(0xFFFFFFFF))
      ..drawImageRect(image, from, to, Paint()..filterQuality = FilterQuality.high);
    final square = await recorder.endRecording().toImage(side, side);
    final pixels = await square.toByteData(format: ui.ImageByteFormat.rawRgba);
    square.dispose();
    final jpeg = img.encodeJpg(img.Image.fromBytes(width: side, height: side, bytes: pixels!.buffer, numChannels: 4), quality: 85);
    if (mounted) Navigator.of(context).pop(jpeg);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Move and scale')),
      body: SafeArea(
        child: _unreadable
            ? const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('That picture could not be opened. Choose another one.', key: Key('crop-unreadable'), textAlign: TextAlign.center)))
            : _image == null
                ? const Center(child: CircularProgressIndicator())
                : Column(
                    children: [
                      Expanded(child: LayoutBuilder(builder: (context, box) => Center(child: _cropper(math.max(1, math.min(box.maxWidth, box.maxHeight) - 32))))),
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: SizedBox(width: double.infinity, child: FilledButton(key: const Key('crop-use'), onPressed: _working ? null : _use, child: Text(_working ? 'Working...' : 'Use photo'))),
                      ),
                    ],
                  ),
      ),
    );
  }

  Widget _cropper(double frame) {
    if (_view == null || frame != _frame) {
      _frame = frame;
      final at = centredOffset(image: _size, frame: frame);
      _view?.dispose();
      _view = TransformationController(Matrix4.identity()..setTranslationRaw(at.dx, at.dy, 0));
    }
    final fit = frame / math.min(_image!.width, _image!.height);
    return SizedBox(
      key: const Key('crop-frame'),
      width: frame,
      height: frame,
      child: Stack(
        children: [
          ClipRect(
            child: InteractiveViewer(
              key: const Key('crop-viewer'),
              transformationController: _view,
              constrained: false,
              minScale: 1,
              maxScale: 5,
              child: RawImage(image: _image, width: _image!.width * fit, height: _image!.height * fit, fit: BoxFit.fill),
            ),
          ),
          // The circle the picture is shown in around the app.
          IgnorePointer(child: Container(decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Theme.of(context).colorScheme.primary, width: 2)))),
        ],
      ),
    );
  }
}
