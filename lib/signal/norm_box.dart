/// A box in the upright camera frame, each edge from 0 to 1.
class NormBox {
  const NormBox(this.left, this.top, this.right, this.bottom);

  final double left;
  final double top;
  final double right;
  final double bottom;

  double get centerX => (left + right) / 2;
  double get centerY => (top + bottom) / 2;
  double get width => right - left;
  double get height => bottom - top;
  double get area => width <= 0 || height <= 0 ? 0 : width * height;

  /// Overlap divided by union, from 0 (apart) to 1 (same box).
  double iou(NormBox other) {
    final x1 = left > other.left ? left : other.left;
    final y1 = top > other.top ? top : other.top;
    final x2 = right < other.right ? right : other.right;
    final y2 = bottom < other.bottom ? bottom : other.bottom;
    final inter = NormBox(x1, y1, x2, y2).area;
    final union = area + other.area - inter;
    return union <= 0 ? 0 : inter / union;
  }

  @override
  String toString() =>
      'NormBox(${left.toStringAsFixed(3)}, '
      '${top.toStringAsFixed(3)}, ${right.toStringAsFixed(3)}, '
      '${bottom.toStringAsFixed(3)})';
}
