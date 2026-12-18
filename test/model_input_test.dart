import 'dart:typed_data';

import 'package:crosswalk_eyes/detection/model_input.dart';
import 'package:crosswalk_eyes/detection/raw_frame.dart';
import 'package:flutter_test/flutter_test.dart';

/// A BGRA frame of [w] x [h] filled with grey, with one red pixel.
RawFrame bgraWithRedPixel(int w, int h, int rx, int ry, {int rotation = 0}) {
  final bytes = Uint8List(w * h * 4);
  for (var i = 0; i < w * h; i++) {
    bytes[i * 4] = 50;
    bytes[i * 4 + 1] = 50;
    bytes[i * 4 + 2] = 50;
    bytes[i * 4 + 3] = 255;
  }
  final o = (ry * w + rx) * 4;
  bytes[o] = 0; // B
  bytes[o + 1] = 0; // G
  bytes[o + 2] = 255; // R
  return RawFrame(
    format: RawFormat.bgra8888,
    width: w,
    height: h,
    planes: [bytes],
    bytesPerRow: [w * 4],
    bytesPerPixel: [4],
    rotationDegrees: rotation,
  );
}

/// Where the reddest pixel of a model input is, as (x, y).
(int, int) reddest(Float32List input, int size) {
  final plane = size * size;
  var best = -1.0;
  var at = (0, 0);
  for (var i = 0; i < plane; i++) {
    final redness = input[i] - input[plane + i];
    if (redness > best) {
      best = redness;
      at = (i % size, i ~/ size);
    }
  }
  return at;
}

void main() {
  test('uprightSize swaps sides for 90 and 270 degrees', () {
    expect(uprightSize(bgraWithRedPixel(8, 4, 0, 0)), (8, 4));
    expect(uprightSize(bgraWithRedPixel(8, 4, 0, 0, rotation: 90)), (4, 8));
    expect(uprightSize(bgraWithRedPixel(8, 4, 0, 0, rotation: 270)), (4, 8));
  });

  test('letterbox pads a wide crop top and bottom', () {
    final lb = Letterbox(const Crop(0, 0, 200, 100), 64);
    expect(lb.scale, closeTo(0.32, 1e-9));
    expect(lb.padX, closeTo(0, 1e-9));
    expect(lb.padY, closeTo(16, 1e-9));
    expect(lb.toFrameX(32), closeTo(100, 1e-9));
    expect(lb.toFrameY(16), closeTo(0, 1e-9));
  });

  test('values are 0 to 1, channels first, grey bars outside the crop', () {
    final f = bgraWithRedPixel(32, 16, 0, 0);
    final lb = Letterbox(Crop.full(32, 16), 32);
    final input = buildModelInput(f, lb);
    expect(input.length, 3 * 32 * 32);
    // top rows are padding
    expect(input[0], closeTo(padValue, 1e-6));
    // middle of the picture is the frame's grey (50 / 255)
    expect(input[16 * 32 + 16], closeTo(50 / 255, 1e-3));
  });

  test('pixels land in the right place for each rotation', () {
    // Sensor 40 x 20, red pixel near the sensor's top-left corner.
    for (final (rotation, expected) in [
      (0, (4, 2)),
      // Rotating clockwise 90: sensor (x, y) goes to upright (h - 1 - y, x).
      (90, (20 - 1 - 2, 4)),
      (180, (40 - 1 - 4, 20 - 1 - 2)),
      (270, (2, 40 - 1 - 4)),
    ]) {
      final f = bgraWithRedPixel(40, 20, 4, 2, rotation: rotation);
      final (uw, uh) = uprightSize(f);
      final lb = Letterbox(Crop.full(uw, uh), 40);
      final (x, y) = reddest(buildModelInput(f, lb), 40);
      final fx = lb.toFrameX(x + 0.5);
      final fy = lb.toFrameY(y + 0.5);
      expect(fx, closeTo(expected.$1 + 0.5, 1.0), reason: 'rotation $rotation');
      expect(fy, closeTo(expected.$2 + 0.5, 1.0), reason: 'rotation $rotation');
    }
  });

  test('a centre crop zooms in', () {
    final f = bgraWithRedPixel(100, 100, 50, 50);
    final crop = Crop.centreSquare(100, 100, fraction: 0.5);
    expect(crop.left, 25);
    expect(crop.width, 50);
    final lb = Letterbox(crop, 100);
    expect(lb.scale, 2);
    final (x, y) = reddest(buildModelInput(f, lb), 100);
    expect(x, closeTo(50, 2));
    expect(y, closeTo(50, 2));
  });

  test('boxes map back to the whole frame, 0 to 1', () {
    final crop = Crop.centreSquare(100, 200, fraction: 0.5);
    final lb = Letterbox(crop, 640);
    final b = lb.toNorm(0, 0, 640, 640, 100, 200);
    expect(b.left, closeTo(0.25, 1e-9));
    expect(b.right, closeTo(0.75, 1e-9));
    expect(b.top, closeTo(75 / 200, 1e-9));
    expect(b.bottom, closeTo(125 / 200, 1e-9));
  });
}
