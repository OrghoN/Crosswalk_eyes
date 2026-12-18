import 'dart:typed_data';

import 'package:crosswalk_eyes/detection/model_detector.dart';
import 'package:crosswalk_eyes/detection/yolo_decoder.dart';
import 'package:crosswalk_eyes/signal/signal_state.dart';
import 'package:flutter_test/flutter_test.dart';

/// Builds a fake model output with [n] anchors. Each entry of [anchors] is
/// (index, cx, cy, w, h, dontWalkScore, walkScore) with box values as
/// fractions of the input, as the exported model gives them.
Float32List fakeOutput(int n, List<List<double>> anchors) {
  final out = Float32List(6 * n);
  for (final a in anchors) {
    final i = a[0].toInt();
    for (var r = 0; r < 6; r++) {
      out[r * n + i] = a[r + 1];
    }
  }
  return out;
}

void main() {
  group('decodeYolo', () {
    test('finds a walk box and scales it to input pixels', () {
      final out = fakeOutput(100, [
        [7, 0.5, 0.25, 0.1, 0.2, 0.05, 0.9],
      ]);
      final boxes = decodeYolo(out);
      expect(boxes, hasLength(1));
      final b = boxes.single;
      expect(b.cls, SignalClass.walk);
      expect(b.score, closeTo(0.9, 1e-6));
      expect(b.x1, closeTo(288, 1e-3));
      expect(b.y1, closeTo(96, 1e-3));
      expect(b.x2, closeTo(352, 1e-3));
      expect(b.y2, closeTo(224, 1e-3));
    });

    test('drops boxes below the score threshold', () {
      final out = fakeOutput(50, [
        [1, 0.5, 0.5, 0.1, 0.1, 0.2, 0.1],
      ]);
      expect(decodeYolo(out), isEmpty);
    });

    test('keeps only the most confident of overlapping boxes, any class', () {
      final out = fakeOutput(50, [
        [1, 0.5, 0.5, 0.1, 0.2, 0.8, 0.0],
        [2, 0.505, 0.5, 0.1, 0.2, 0.0, 0.6],
        [3, 0.1, 0.1, 0.05, 0.1, 0.7, 0.0],
      ]);
      final boxes = decodeYolo(out);
      expect(boxes, hasLength(2));
      expect(boxes[0].cls, SignalClass.dontWalk);
      expect(boxes[0].score, closeTo(0.8, 1e-6));
      expect(boxes[1].score, closeTo(0.7, 1e-6));
    });

    test('rejects an output of the wrong size', () {
      expect(() => decodeYolo(Float32List(7)), throwsArgumentError);
    });
  });

  group('mergeBoxes', () {
    const config = ModelConfig();
    LabelledBox box(FrameObservation o, double s, double x) =>
        LabelledBox(o, s, NormBox(x, 0.2, x + 0.05, 0.3));

    test('nothing found is none', () {
      expect(mergeBoxes([], config).observation, FrameObservation.none);
    });

    test('a weak box is none', () {
      final d = mergeBoxes([box(FrameObservation.walk, 0.3, 0.4)], config);
      expect(d.observation, FrameObservation.none);
      expect(d.boxes, hasLength(1));
    });

    test('the same signal seen in both crops counts once', () {
      final d = mergeBoxes([
        box(FrameObservation.walk, 0.6, 0.4),
        box(FrameObservation.walk, 0.8, 0.401),
      ], config);
      expect(d.observation, FrameObservation.walk);
      expect(d.confidence, closeTo(0.8, 1e-9));
      expect(d.boxes, hasLength(1));
      expect(d.centerX, closeTo(0.426, 1e-9));
    });

    test('confident walk and hand in different places is a conflict', () {
      final d = mergeBoxes([
        box(FrameObservation.walk, 0.7, 0.1),
        box(FrameObservation.hand, 0.6, 0.7),
      ], config);
      expect(d.observation, FrameObservation.conflict);
    });

    test('a weak second symbol does not cause a conflict', () {
      final d = mergeBoxes([
        box(FrameObservation.hand, 0.8, 0.1),
        box(FrameObservation.walk, 0.4, 0.7),
      ], config);
      expect(d.observation, FrameObservation.hand);
    });
  });

  group('CropScheduler', () {
    test('uses every crop while frames are quick', () {
      final s = CropScheduler(const ModelConfig());
      for (var i = 0; i < 20; i++) {
        s.record(300, 2);
      }
      expect(s.slowMode, isFalse);
      expect(s.fractions, const ModelConfig().cropFractions);
    });

    test('drops to the zoomed crop when frames are slow, and stays', () {
      final s = CropScheduler(const ModelConfig());
      s.record(5000, 2); // start-up frames don't count
      s.record(5000, 2);
      expect(s.slowMode, isFalse);
      for (var i = 0; i < 5; i++) {
        s.record(1500, 2);
      }
      expect(s.slowMode, isTrue);
      expect(s.fractions, const ModelConfig().slowCropFractions);
      for (var i = 0; i < 20; i++) {
        s.record(200, 1);
      }
      expect(s.fractions, const ModelConfig().slowCropFractions);
    });

    test('one slow frame alone does not switch', () {
      final s = CropScheduler(const ModelConfig());
      for (var i = 0; i < 5; i++) {
        s.record(300, 2);
      }
      s.record(2000, 2);
      expect(s.slowMode, isFalse);
    });
  });
}
