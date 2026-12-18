import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../signal/signal_state.dart';

/// Testing aid: draws what the detector found over the camera view, and the
/// square areas the model looks at. Hidden from screen readers by the
/// preview's ExcludeSemantics.
class DetectionOverlay extends StatelessWidget {
  const DetectionOverlay({
    super.key,
    required this.detection,
    required this.cropFractions,
  });

  final Detection? detection;
  final List<double> cropFractions;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _OverlayPainter(detection, cropFractions),
    );
  }
}

class _OverlayPainter extends CustomPainter {
  _OverlayPainter(this.detection, this.cropFractions);

  final Detection? detection;
  final List<double> cropFractions;

  @override
  void paint(Canvas canvas, Size size) {
    final cropPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = Colors.white38;
    final shortSide = math.min(size.width, size.height);
    for (final f in cropFractions) {
      final side = shortSide * f;
      canvas.drawRect(
        Rect.fromCenter(
          center: size.center(Offset.zero),
          width: side,
          height: side,
        ),
        cropPaint,
      );
    }

    final d = detection;
    if (d == null) return;
    for (final b in d.boxes) {
      final colour = b.observation == FrameObservation.walk
          ? Colors.lightGreenAccent
          : Colors.deepOrangeAccent;
      final rect = Rect.fromLTRB(
        b.box.left * size.width,
        b.box.top * size.height,
        b.box.right * size.width,
        b.box.bottom * size.height,
      ).inflate(4);
      canvas.drawRect(
        rect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..color = colour,
      );
      final label = b.observation == FrameObservation.walk ? 'walk' : 'hand';
      final tp = TextPainter(
        text: TextSpan(
          text: '$label ${(b.score * 100).round()}%',
          style: TextStyle(
            color: Colors.black,
            backgroundColor: colour,
            fontSize: 28,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(rect.left, math.max(0, rect.top - tp.height)));
    }
  }

  @override
  bool shouldRepaint(_OverlayPainter old) =>
      old.detection != detection || old.cropFractions != cropFractions;
}
