import 'dart:math' as math;
import 'dart:typed_data';

import '../signal/signal_state.dart';
import 'rgb_frame.dart';
import 'signal_detector.dart';

/// Thresholds for [HeuristicDetector].
class HeuristicConfig {
  const HeuristicConfig({
    this.darkMaxValue = 0.22,
    this.orangeMinSaturation = 0.45,
    this.orangeMinValue = 0.55,
    this.orangeMinHue = 5,
    this.orangeMaxHue = 50,
    this.whiteMaxSaturation = 0.25,
    this.whiteMinValue = 0.70,
    this.minAreaFraction = 0.0004,
    this.maxAreaFraction = 0.06,
    this.minAspect = 0.35,
    this.maxAspect = 2.8,
    this.minFill = 0.15,
    this.maxOrangeFill = 0.85,
    this.maxWhiteFill = 0.65,
    this.minHandDarkRing = 0.45,
    this.minWalkDarkRing = 0.55,
  });

  final double darkMaxValue;
  final double orangeMinSaturation;
  final double orangeMinValue;
  final double orangeMinHue;
  final double orangeMaxHue;
  final double whiteMaxSaturation;
  final double whiteMinValue;
  final double minAreaFraction;
  final double maxAreaFraction;
  final double minAspect;
  final double maxAspect;
  final double minFill;

  /// Round lights (street lamps) fill about 0.79 of their box, so the walking
  /// person, which is thinner, must stay below this.
  final double maxWhiteFill;
  final double maxOrangeFill;

  /// Share of the ring around a blob that must be dark (the signal housing).
  final double minHandDarkRing;
  final double minWalkDarkRing;
}

const int _other = 0;
const int _orange = 1;
const int _white = 2;
const int _dark = 3;

class _Blob {
  _Blob(this.kind, this.x, this.y)
      : minX = x,
        maxX = x,
        minY = y,
        maxY = y;

  final int kind;
  final int x;
  final int y;
  int minX, maxX, minY, maxY;
  int count = 0;
  int sumX = 0;
  int sumY = 0;
}

/// A colour-and-shape prototype detector. It looks for a bright orange
/// (hand) or white (walking person) shape surrounded by a dark housing.
///
/// This is a stand-in until a trained model exists. It has not been
/// validated on real intersections, so the app labels it as a prototype.
class HeuristicDetector implements SignalDetector {
  const HeuristicDetector({this.config = const HeuristicConfig()});

  final HeuristicConfig config;

  @override
  Detection detect(RgbFrame frame) {
    final w = frame.width;
    final h = frame.height;
    final n = w * h;
    if (n == 0) return const Detection.none();

    final kinds = Uint8List(n);
    for (var i = 0; i < n; i++) {
      kinds[i] = _classify(
        frame.rgb[i * 3],
        frame.rgb[i * 3 + 1],
        frame.rgb[i * 3 + 2],
      );
    }

    final labels = Int32List(n)..fillRange(0, n, -1);
    final blobs = <_Blob>[];
    final stack = <int>[];
    for (var start = 0; start < n; start++) {
      final kind = kinds[start];
      if ((kind != _orange && kind != _white) || labels[start] != -1) continue;
      final blob = _Blob(kind, start % w, start ~/ w);
      final id = blobs.length;
      blobs.add(blob);
      labels[start] = id;
      stack.add(start);
      while (stack.isNotEmpty) {
        final p = stack.removeLast();
        final x = p % w;
        final y = p ~/ w;
        blob
          ..count += 1
          ..sumX += x
          ..sumY += y
          ..minX = math.min(blob.minX, x)
          ..maxX = math.max(blob.maxX, x)
          ..minY = math.min(blob.minY, y)
          ..maxY = math.max(blob.maxY, y);
        void visit(int q) {
          if (kinds[q] == kind && labels[q] == -1) {
            labels[q] = id;
            stack.add(q);
          }
        }

        if (x > 0) visit(p - 1);
        if (x < w - 1) visit(p + 1);
        if (y > 0) visit(p - w);
        if (y < h - 1) visit(p + w);
      }
    }

    _Scored? bestHand;
    _Scored? bestWalk;
    for (final blob in blobs) {
      final scored = _score(blob, kinds, w, h);
      if (scored == null) continue;
      if (blob.kind == _orange) {
        if (bestHand == null || scored.confidence > bestHand.confidence) {
          bestHand = scored;
        }
      } else {
        if (bestWalk == null || scored.confidence > bestWalk.confidence) {
          bestWalk = scored;
        }
      }
    }

    if (bestHand != null && bestWalk != null) {
      return Detection(
        FrameObservation.conflict,
        confidence: math.min(bestHand.confidence, bestWalk.confidence),
      );
    }
    final best = bestHand ?? bestWalk;
    if (best == null) return const Detection.none();
    return Detection(
      identical(best, bestHand) ? FrameObservation.hand : FrameObservation.walk,
      confidence: best.confidence,
      centerX: best.centerX,
      centerY: best.centerY,
    );
  }

  int _classify(int r, int g, int b) {
    final maxC = math.max(r, math.max(g, b));
    final minC = math.min(r, math.min(g, b));
    final value = maxC / 255;
    if (value < config.darkMaxValue) return _dark;
    final saturation = maxC == 0 ? 0.0 : (maxC - minC) / maxC;
    if (saturation >= config.orangeMinSaturation &&
        value >= config.orangeMinValue &&
        maxC == r) {
      final hue = 60.0 * (g - b) / (maxC - minC);
      if (hue >= config.orangeMinHue && hue <= config.orangeMaxHue) {
        return _orange;
      }
    }
    if (saturation <= config.whiteMaxSaturation &&
        value >= config.whiteMinValue) {
      return _white;
    }
    return _other;
  }

  _Scored? _score(_Blob blob, Uint8List kinds, int w, int h) {
    final n = w * h;
    final area = blob.count / n;
    if (area < config.minAreaFraction || area > config.maxAreaFraction) {
      return null;
    }
    final bw = blob.maxX - blob.minX + 1;
    final bh = blob.maxY - blob.minY + 1;
    final aspect = bw / bh;
    if (aspect < config.minAspect || aspect > config.maxAspect) return null;
    final fill = blob.count / (bw * bh);
    final maxFill =
        blob.kind == _white ? config.maxWhiteFill : config.maxOrangeFill;
    if (fill < config.minFill || fill > maxFill) return null;

    // Look at a ring around the blob: a real signal sits in a dark housing.
    final pad = math.max(2, (math.max(bw, bh) * 0.5).round());
    final x0 = math.max(0, blob.minX - pad);
    final x1 = math.min(w - 1, blob.maxX + pad);
    final y0 = math.max(0, blob.minY - pad);
    final y1 = math.min(h - 1, blob.maxY + pad);
    var ring = 0;
    var dark = 0;
    for (var y = y0; y <= y1; y++) {
      for (var x = x0; x <= x1; x++) {
        final inside = x >= blob.minX &&
            x <= blob.maxX &&
            y >= blob.minY &&
            y <= blob.maxY;
        if (inside) continue;
        ring++;
        if (kinds[y * w + x] == _dark) dark++;
      }
    }
    if (ring == 0) return null;
    final darkShare = dark / ring;
    final minDark =
        blob.kind == _white ? config.minWalkDarkRing : config.minHandDarkRing;
    if (darkShare < minDark) return null;

    final confidence = 0.5 + 0.5 * (darkShare - minDark) / (1 - minDark);
    return _Scored(
      confidence: confidence.clamp(0.0, 1.0).toDouble(),
      centerX: (blob.sumX / blob.count + 0.5) / w,
      centerY: (blob.sumY / blob.count + 0.5) / h,
    );
  }
}

class _Scored {
  const _Scored({
    required this.confidence,
    required this.centerX,
    required this.centerY,
  });

  final double confidence;
  final double centerX;
  final double centerY;
}
