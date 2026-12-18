import 'dart:typed_data';

/// A small, upright RGB image: 3 bytes per pixel, rows top to bottom.
class RgbFrame {
  RgbFrame(this.width, this.height, this.rgb)
      : assert(rgb.length == width * height * 3);

  /// A frame filled with one colour.
  factory RgbFrame.filled(int width, int height, int r, int g, int b) {
    final rgb = Uint8List(width * height * 3);
    for (var i = 0; i < width * height; i++) {
      rgb[i * 3] = r;
      rgb[i * 3 + 1] = g;
      rgb[i * 3 + 2] = b;
    }
    return RgbFrame(width, height, rgb);
  }

  final int width;
  final int height;
  final Uint8List rgb;

  void setPixel(int x, int y, int r, int g, int b) {
    final i = (y * width + x) * 3;
    rgb[i] = r;
    rgb[i + 1] = g;
    rgb[i + 2] = b;
  }

  /// Fill the rectangle from (x0, y0) inclusive to (x1, y1) exclusive.
  void fillRect(int x0, int y0, int x1, int y1, int r, int g, int b) {
    for (var y = y0; y < y1; y++) {
      for (var x = x0; x < x1; x++) {
        setPixel(x, y, r, g, b);
      }
    }
  }
}
