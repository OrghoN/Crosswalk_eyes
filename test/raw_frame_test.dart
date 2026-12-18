import 'dart:typed_data';

import 'package:crosswalk_eyes/detection/raw_frame.dart';
import 'package:crosswalk_eyes/detection/rgb_frame.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('rotating 90 degrees swaps width and height and moves pixels', () {
    final f = RgbFrame.filled(4, 2, 0, 0, 0);
    f.setPixel(0, 0, 255, 0, 0); // top-left
    final r = rotate(f, 90);
    expect(r.width, 2);
    expect(r.height, 4);
    // Clockwise: the old top-left ends up top-right.
    expect(r.rgb[(0 * 2 + 1) * 3], 255);
  });

  test('rotating 360 degrees in steps gives the original back', () {
    final f = RgbFrame.filled(3, 2, 0, 0, 0);
    f.setPixel(2, 1, 1, 2, 3);
    final r = rotate(rotate(rotate(rotate(f, 90), 90), 90), 90);
    expect(r.rgb, f.rgb);
  });

  test('grey YUV converts to grey RGB and is downscaled', () {
    const w = 640, h = 480;
    final raw = RawFrame(
      format: RawFormat.yuv420,
      width: w,
      height: h,
      planes: [
        Uint8List(w * h)..fillRange(0, w * h, 128),
        Uint8List(w * h ~/ 4)..fillRange(0, w * h ~/ 4, 128),
        Uint8List(w * h ~/ 4)..fillRange(0, w * h ~/ 4, 128),
      ],
      bytesPerRow: const [w, w ~/ 2, w ~/ 2],
      bytesPerPixel: const [1, 1, 1],
      rotationDegrees: 90,
    );
    final rgb = rawToRgb(raw);
    expect(rgb.width, 120);
    expect(rgb.height, 160);
    expect(rgb.rgb.every((v) => v == 128), isTrue);
  });

  test('BGRA converts channels in the right order', () {
    final bytes = Uint8List(2 * 2 * 4);
    for (var i = 0; i < 4; i++) {
      bytes[i * 4] = 10; // B
      bytes[i * 4 + 1] = 20; // G
      bytes[i * 4 + 2] = 30; // R
      bytes[i * 4 + 3] = 255;
    }
    final rgb = rawToRgb(
      RawFrame(
        format: RawFormat.bgra8888,
        width: 2,
        height: 2,
        planes: [bytes],
        bytesPerRow: const [8],
        bytesPerPixel: const [4],
        rotationDegrees: 0,
      ),
    );
    expect(rgb.rgb.sublist(0, 3), [30, 20, 10]);
  });
}
