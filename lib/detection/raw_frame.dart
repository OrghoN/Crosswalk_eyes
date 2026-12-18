import 'dart:math' as math;
import 'dart:typed_data';

import 'rgb_frame.dart';

/// Pixel layouts the camera plugin can hand us.
enum RawFormat { yuv420, bgra8888 }

/// A camera frame copied into plain Dart data, so it can be sent to a
/// background isolate.
class RawFrame {
  const RawFrame({
    required this.format,
    required this.width,
    required this.height,
    required this.planes,
    required this.bytesPerRow,
    required this.bytesPerPixel,
    required this.rotationDegrees,
  });

  final RawFormat format;
  final int width;
  final int height;
  final List<Uint8List> planes;
  final List<int> bytesPerRow;
  final List<int> bytesPerPixel;

  /// Clockwise rotation needed to make the image upright (0, 90, 180, 270).
  final int rotationDegrees;
}

/// Shrinks [frame] so its long side is about [targetLongSide] pixels,
/// averaging blocks of pixels, converts it to RGB and rotates it upright.
RgbFrame rawToRgb(RawFrame frame, {int targetLongSide = 160}) {
  final longSide = math.max(frame.width, frame.height);
  final block = math.max(1, longSide ~/ targetLongSide);
  final sw = frame.width ~/ block;
  final sh = frame.height ~/ block;
  final step = block >= 4 ? 2 : 1;
  final small = Uint8List(sw * sh * 3);

  for (var by = 0; by < sh; by++) {
    for (var bx = 0; bx < sw; bx++) {
      var r = 0, g = 0, b = 0, n = 0;
      for (var dy = 0; dy < block; dy += step) {
        final y = by * block + dy;
        for (var dx = 0; dx < block; dx += step) {
          final x = bx * block + dx;
          final px = _pixel(frame, x, y);
          r += (px >> 16) & 0xff;
          g += (px >> 8) & 0xff;
          b += px & 0xff;
          n++;
        }
      }
      final o = (by * sw + bx) * 3;
      small[o] = r ~/ n;
      small[o + 1] = g ~/ n;
      small[o + 2] = b ~/ n;
    }
  }
  return rotate(RgbFrame(sw, sh, small), frame.rotationDegrees);
}

/// Colour of the sensor pixel at ([x], [y]) as 0xRRGGBB.
int rawPixel(RawFrame f, int x, int y) => _pixel(f, x, y);

int _pixel(RawFrame f, int x, int y) {
  switch (f.format) {
    case RawFormat.bgra8888:
      final p = f.planes[0];
      final i = y * f.bytesPerRow[0] + x * 4;
      return (p[i + 2] << 16) | (p[i + 1] << 8) | p[i];
    case RawFormat.yuv420:
      final yy = f.planes[0][y * f.bytesPerRow[0] + x];
      final uvx = x >> 1;
      final uvy = y >> 1;
      final u =
          f.planes[1][uvy * f.bytesPerRow[1] + uvx * f.bytesPerPixel[1]] - 128;
      final v =
          f.planes[2][uvy * f.bytesPerRow[2] + uvx * f.bytesPerPixel[2]] - 128;
      final r = _byte(yy + 1.402 * v);
      final g = _byte(yy - 0.344136 * u - 0.714136 * v);
      final b = _byte(yy + 1.772 * u);
      return (r << 16) | (g << 8) | b;
  }
}

int _byte(double value) {
  final v = value.round();
  if (v < 0) return 0;
  if (v > 255) return 255;
  return v;
}

/// Rotates [src] clockwise by [degrees] (0, 90, 180 or 270).
RgbFrame rotate(RgbFrame src, int degrees) {
  final d = ((degrees % 360) + 360) % 360;
  if (d == 0) return src;
  final w = src.width;
  final h = src.height;
  final outW = d == 180 ? w : h;
  final outH = d == 180 ? h : w;
  final out = Uint8List(outW * outH * 3);
  for (var oy = 0; oy < outH; oy++) {
    for (var ox = 0; ox < outW; ox++) {
      int sx, sy;
      switch (d) {
        case 90:
          sx = oy;
          sy = h - 1 - ox;
        case 180:
          sx = w - 1 - ox;
          sy = h - 1 - oy;
        default: // 270
          sx = w - 1 - oy;
          sy = ox;
      }
      final si = (sy * w + sx) * 3;
      final oi = (oy * outW + ox) * 3;
      out[oi] = src.rgb[si];
      out[oi + 1] = src.rgb[si + 1];
      out[oi + 2] = src.rgb[si + 2];
    }
  }
  return RgbFrame(outW, outH, out);
}
