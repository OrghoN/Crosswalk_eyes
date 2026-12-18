import 'dart:typed_data';

/// The model's classes, in its output order.
enum SignalClass { dontWalk, walk }

/// One box the model found, in model input pixels (0 to [inputSize]).
class YoloBox {
  const YoloBox(this.cls, this.score, this.x1, this.y1, this.x2, this.y2);

  final SignalClass cls;
  final double score;
  final double x1;
  final double y1;
  final double x2;
  final double y2;

  double get area {
    final w = x2 - x1;
    final h = y2 - y1;
    return w <= 0 || h <= 0 ? 0 : w * h;
  }

  double iou(YoloBox o) {
    final ix1 = x1 > o.x1 ? x1 : o.x1;
    final iy1 = y1 > o.y1 ? y1 : o.y1;
    final ix2 = x2 < o.x2 ? x2 : o.x2;
    final iy2 = y2 < o.y2 ? y2 : o.y2;
    final iw = ix2 - ix1;
    final ih = iy2 - iy1;
    if (iw <= 0 || ih <= 0) return 0;
    final inter = iw * ih;
    return inter / (area + o.area - inter);
  }

  @override
  String toString() =>
      'YoloBox($cls, ${score.toStringAsFixed(3)}, '
      '${x1.round()}, ${y1.round()}, ${x2.round()}, ${y2.round()})';
}

/// Reads a YOLOv8 detection output.
///
/// [output] is the model's single output tensor, shape (1, 4 + classes, N),
/// laid out row by row: N centre x values, then N centre y values, widths,
/// heights, then N scores for each class. Scores are already 0 to 1.
///
/// The exported model gives box values as fractions of the input, so they
/// are multiplied by [inputSize] when [normalized] is true.
///
/// Overlapping boxes are removed whatever their class (one signal head
/// shows one symbol at a time), keeping the most confident.
List<YoloBox> decodeYolo(
  Float32List output, {
  int classes = 2,
  double inputSize = 640,
  bool normalized = true,
  double scoreThreshold = 0.25,
  double iouThreshold = 0.45,
  int maxBoxes = 20,
}) {
  final rows = 4 + classes;
  if (output.length % rows != 0) {
    throw ArgumentError(
      'Output length ${output.length} is not a multiple '
      'of $rows',
    );
  }
  final n = output.length ~/ rows;
  final k = normalized ? inputSize : 1.0;

  final candidates = <YoloBox>[];
  for (var i = 0; i < n; i++) {
    var best = 0;
    var bestScore = output[4 * n + i];
    for (var c = 1; c < classes; c++) {
      final s = output[(4 + c) * n + i];
      if (s > bestScore) {
        bestScore = s;
        best = c;
      }
    }
    if (bestScore < scoreThreshold) continue;
    final cx = output[i] * k;
    final cy = output[n + i] * k;
    final w = output[2 * n + i] * k;
    final h = output[3 * n + i] * k;
    candidates.add(
      YoloBox(
        SignalClass.values[best],
        bestScore,
        cx - w / 2,
        cy - h / 2,
        cx + w / 2,
        cy + h / 2,
      ),
    );
  }
  candidates.sort((a, b) => b.score.compareTo(a.score));

  final kept = <YoloBox>[];
  for (final box in candidates) {
    if (kept.length >= maxBoxes) break;
    if (kept.every((k) => k.iou(box) < iouThreshold)) kept.add(box);
  }
  return kept;
}
