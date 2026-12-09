import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';
import 'bottle_art.dart';

/// How long the whole thing takes: the shake, the pop, then the last piece of the splash landing.
const Duration bottlePopLength = Duration(milliseconds: 1870);

/// The BottlesUp bottle on the launch screen: it shakes, pops, and the splash bursts out of the neck. The timing is the design prototype's
/// (`index.css` on the `prototype-web` branch). With the phone's reduce-motion setting on it is drawn finished and nothing moves.
class BottlePop extends StatefulWidget {
  const BottlePop({super.key, this.width = 104});

  final double width;

  @override
  State<BottlePop> createState() => _BottlePopState();
}

class _BottlePopState extends State<BottlePop> with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(vsync: this, duration: bottlePopLength);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _clock.value = 1;
    } else if (!_started) {
      _clock.forward();
    }
    _started = true;
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The wordmark beside it is what a screen reader says.
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size(widget.width, widget.width * bottleArtHeight / bottleArtWidth),
        painter: BottlePopPainter(clock: _clock, color: context.bu.orange),
      ),
    );
  }
}

/// Where the bottle is: how far it is tipped, in radians, and the small jolt of the pop (down and to the left by [jolt], shrunk to [size]).
typedef BottlePose = ({double turn, double jolt, double size});

/// Where one piece of the splash is: [away] is the share of its starting distance still to go (below zero it has overshot), [size] its scale.
typedef PiecePose = ({double opacity, double away, double size});

const Cubic _shakeCurve = Cubic(0.36, 0.07, 0.19, 0.97);
const Cubic _popCurve = Cubic(0.2, 0.9, 0.3, 1.4);
const Cubic _burstCurve = Cubic(0.2, 0.9, 0.25, 1.25);

/// A value that passes through [stops] (share of the time, value), eased between each pair.
double _through(List<(double, double)> stops, double at, Curve curve) {
  for (var i = 1; i < stops.length; i++) {
    final (from, a) = stops[i - 1];
    final (to, b) = stops[i];
    if (at <= to) return lerpDouble(a, b, curve.transform(((at - from) / (to - from)).clamp(0.0, 1.0)))!;
  }
  return stops.last.$2;
}

/// The bottle [seconds] after the start. It shakes from 0.15 s to 0.85 s, then pops until 1.2 s.
BottlePose bottlePose(double seconds) {
  final shake = ((seconds - 0.15) / 0.7).clamp(0.0, 1.0);
  final pop = ((seconds - 0.85) / 0.35).clamp(0.0, 1.0);
  final degrees = _through(const [(0, 0), (0.15, -7), (0.3, 6), (0.45, -6), (0.6, 5), (0.75, -3), (0.9, 2), (1, 0)], shake, _shakeCurve);
  return (
    turn: degrees * math.pi / 180,
    jolt: _through(const [(0, 0), (0.4, 1.5), (1, 0)], pop, _popCurve),
    size: _through(const [(0, 1), (0.4, 0.96), (1, 1)], pop, _popCurve),
  );
}

/// Piece number [index] of the splash [seconds] after the start. The pieces leave one after another from 0.9 s.
PiecePose piecePose(int index, double seconds) {
  final at = ((seconds - 0.9 - index * 0.035) / 0.55).clamp(0.0, 1.0);
  return (
    opacity: _through(const [(0, 0), (0.35, 1), (1, 1)], at, _burstCurve).clamp(0.0, 1.0),
    away: _through(const [(0, 1), (0.7, -0.12), (1, 0)], at, _burstCurve),
    size: _through(const [(0, 0.2), (0.7, 1.12), (1, 1)], at, _burstCurve),
  );
}

/// The artwork is drawn with straight lines only, so this reads only the four commands that needs (move, line, level, upright) and close.
Path straightLinePath(String d) {
  final path = Path();
  var x = 0.0;
  var y = 0.0;
  for (final m in RegExp(r'([A-Za-z])([^A-Za-z]*)').allMatches(d)) {
    final text = m[2]!.trim();
    final n = text.isEmpty ? const <double>[] : [for (final v in text.split(RegExp(r'[ ,]+'))) double.parse(v)];
    switch (m[1]) {
      case 'M':
        x = n[0];
        y = n[1];
        path.moveTo(x, y);
      case 'L':
        x = n[0];
        y = n[1];
        path.lineTo(x, y);
      case 'H':
        x = n[0];
        path.lineTo(x, y);
      case 'V':
        y = n[0];
        path.lineTo(x, y);
      case 'Z':
        path.close();
      default:
        throw FormatException('Unknown path command ${m[1]}');
    }
  }
  return path;
}

final Path _bottle = straightLinePath(bottlePathData)..fillType = PathFillType.evenOdd;
final List<Path> _pieces = [for (final p in splashPieces) straightLinePath(p.d)];

/// The bottle tips about its foot; the splash grows out of the neck.
const Offset _foot = Offset(bottleArtWidth * 0.2, bottleArtHeight * 0.85);
const Offset _neck = Offset(bottleArtWidth * 0.63, bottleArtHeight * 0.35);

class BottlePopPainter extends CustomPainter {
  BottlePopPainter({required this.clock, required this.color}) : super(repaint: clock);

  /// From 0 to 1 over [bottlePopLength].
  final Animation<double> clock;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final seconds = clock.value * bottlePopLength.inMilliseconds / 1000;
    canvas.save();
    canvas.scale(size.width / bottleArtWidth);

    final bottle = bottlePose(seconds);
    canvas.save();
    canvas.translate(_foot.dx, _foot.dy);
    canvas.rotate(bottle.turn);
    canvas.translate(-bottle.jolt, bottle.jolt);
    canvas.scale(bottle.size);
    canvas.translate(-_foot.dx, -_foot.dy);
    canvas.drawPath(_bottle, Paint()..color = color);
    canvas.restore();

    for (var i = 0; i < _pieces.length; i++) {
      final pose = piecePose(i, seconds);
      if (pose.opacity == 0) continue;
      canvas.save();
      canvas.translate(_neck.dx + splashPieces[i].dx * pose.away, _neck.dy + splashPieces[i].dy * pose.away);
      canvas.scale(pose.size);
      canvas.translate(-_neck.dx, -_neck.dy);
      canvas.drawPath(_pieces[i], Paint()..color = color.withValues(alpha: pose.opacity));
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(BottlePopPainter old) => old.clock != clock || old.color != color;
}
