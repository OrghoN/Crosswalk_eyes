import 'dart:math' as math;
import 'dart:typed_data';

import '../signal/norm_box.dart';
import 'raw_frame.dart';

/// A rectangle of the upright camera frame, in upright pixels.
class Crop {
  const Crop(this.left, this.top, this.width, this.height);

  final double left;
  final double top;
  final double width;
  final double height;

  /// A square centred on the frame, [fraction] of the frame's short side.
  factory Crop.centreSquare(int uprightWidth, int uprightHeight,
      {double fraction = 1.0}) {
    final side = math.min(uprightWidth, uprightHeight) * fraction;
    return Crop(
      (uprightWidth - side) / 2,
      (uprightHeight - side) / 2,
      side,
      side,
    );
  }

  /// The whole frame.
  factory Crop.full(int uprightWidth, int uprightHeight) =>
      Crop(0, 0, uprightWidth.toDouble(), uprightHeight.toDouble());

  @override
  String toString() => 'Crop($left, $top, $width, $height)';
}

/// How a crop is fitted into the square model input: scaled to fit and
/// centred, with grey bars filling the rest (a "letterbox").
class Letterbox {
  factory Letterbox(Crop crop, int size) {
    final scale = size / math.max(crop.width, crop.height);
    return Letterbox._(
      crop,
      size,
      scale,
      (size - crop.width * scale) / 2,
      (size - crop.height * scale) / 2,
    );
  }

  Letterbox._(this.crop, this.size, this.scale, this.padX, this.padY);

  final Crop crop;
  final int size;
  final double scale;
  final double padX;
  final double padY;

  /// Model input x to upright frame x.
  double toFrameX(double x) => crop.left + (x - padX) / scale;

  /// Model input y to upright frame y.
  double toFrameY(double y) => crop.top + (y - padY) / scale;

  /// A box in model input pixels to a box in the upright frame, 0 to 1.
  NormBox toNorm(double x1, double y1, double x2, double y2, int frameW,
      int frameH) {
    double cx(double v) => (v / frameW).clamp(0.0, 1.0);
    double cy(double v) => (v / frameH).clamp(0.0, 1.0);
    return NormBox(
      cx(toFrameX(x1)),
      cy(toFrameY(y1)),
      cx(toFrameX(x2)),
      cy(toFrameY(y2)),
    );
  }
}

/// Width and height of [frame] once rotated upright.
(int, int) uprightSize(RawFrame frame) {
  final d = ((frame.rotationDegrees % 360) + 360) % 360;
  return d == 90 || d == 270
      ? (frame.height, frame.width)
      : (frame.width, frame.height);
}

/// Grey used for the letterbox bars, as in training (114 of 255).
const double padValue = 114 / 255;

/// Builds the model's input for one [crop] of [frame]: [size] x [size] RGB,
/// values 0 to 1, channels first (NCHW), the layout the exported model takes.
///
/// Pixels are sampled with bilinear interpolation straight from the camera
/// planes, rotating to upright on the way, so no full-size RGB copy of the
/// frame is ever made.
Float32List buildModelInput(RawFrame frame, Letterbox lb) {
  final size = lb.size;
  final plane = size * size;
  final out = Float32List(3 * plane);
  final (uw, uh) = uprightSize(frame);
  final rot = ((frame.rotationDegrees % 360) + 360) % 360;
  final sw = frame.width;
  final sh = frame.height;

  // Upright (ux, uy) -> sensor (sx, sy), as in rotate() in raw_frame.dart.
  int sensorX(int ux, int uy) => switch (rot) {
        90 => uy,
        180 => sw - 1 - ux,
        270 => sw - 1 - uy,
        _ => ux,
      };
  int sensorY(int ux, int uy) => switch (rot) {
        90 => sh - 1 - ux,
        180 => sh - 1 - uy,
        270 => ux,
        _ => uy,
      };

  final cropRight = lb.crop.left + lb.crop.width;
  final cropBottom = lb.crop.top + lb.crop.height;

  for (var oy = 0; oy < size; oy++) {
    // Sample at pixel centres.
    final fy = lb.toFrameY(oy + 0.5) - 0.5;
    for (var ox = 0; ox < size; ox++) {
      final o = oy * size + ox;
      final fx = lb.toFrameX(ox + 0.5) - 0.5;
      if (fx < lb.crop.left - 0.5 ||
          fy < lb.crop.top - 0.5 ||
          fx > cropRight - 0.5 ||
          fy > cropBottom - 0.5 ||
          fx < -0.5 ||
          fy < -0.5 ||
          fx > uw - 0.5 ||
          fy > uh - 0.5) {
        out[o] = padValue;
        out[plane + o] = padValue;
        out[2 * plane + o] = padValue;
        continue;
      }
      final x0 = fx.floor().clamp(0, uw - 1);
      final y0 = fy.floor().clamp(0, uh - 1);
      final x1 = math.min(x0 + 1, uw - 1);
      final y1 = math.min(y0 + 1, uh - 1);
      final ax = (fx - x0).clamp(0.0, 1.0);
      final ay = (fy - y0).clamp(0.0, 1.0);

      final p00 = rawPixel(frame, sensorX(x0, y0), sensorY(x0, y0));
      final p10 = rawPixel(frame, sensorX(x1, y0), sensorY(x1, y0));
      final p01 = rawPixel(frame, sensorX(x0, y1), sensorY(x0, y1));
      final p11 = rawPixel(frame, sensorX(x1, y1), sensorY(x1, y1));

      for (var c = 0; c < 3; c++) {
        final shift = 16 - 8 * c;
        final v00 = (p00 >> shift) & 0xff;
        final v10 = (p10 >> shift) & 0xff;
        final v01 = (p01 >> shift) & 0xff;
        final v11 = (p11 >> shift) & 0xff;
        final top = v00 + (v10 - v00) * ax;
        final bottom = v01 + (v11 - v01) * ax;
        out[c * plane + o] = (top + (bottom - top) * ay) / 255;
      }
    }
  }
  return out;
}
