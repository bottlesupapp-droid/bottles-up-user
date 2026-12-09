import 'dart:math' as math;
import 'dart:ui';

/// Which square of a picture is inside the frame on the "Move and scale" screen. The picture is first laid out so its shorter side just fills the frame ([fit]), then moved by [offset]
/// and enlarged by [scale]; the answer is in the picture's own pixels and never reaches outside it.
Rect squareCrop({required Size image, required double frame, required double scale, required Offset offset}) {
  final shorter = math.min(image.width, image.height);
  final fit = frame / shorter;
  final side = math.min(frame / scale / fit, shorter);
  final left = (-offset.dx / scale / fit).clamp(0.0, image.width - side);
  final top = (-offset.dy / scale / fit).clamp(0.0, image.height - side);
  return Rect.fromLTWH(left.toDouble(), top.toDouble(), side, side);
}

/// Where the picture sits when the screen opens: its middle in the middle of the frame.
Offset centredOffset({required Size image, required double frame}) {
  final fit = frame / math.min(image.width, image.height);
  return Offset((frame - image.width * fit) / 2, (frame - image.height * fit) / 2);
}
