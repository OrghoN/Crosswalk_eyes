import 'package:crosswalk_eyes/detection/heuristic_detector.dart';
import 'package:crosswalk_eyes/detection/rgb_frame.dart';
import 'package:crosswalk_eyes/signal/signal_state.dart';
import 'package:flutter_test/flutter_test.dart';

const detector = HeuristicDetector();

/// A grey street scene, 160 x 120.
RgbFrame street() => RgbFrame.filled(160, 120, 110, 110, 110);

/// Draws a dark signal housing with a lit, roughly hand-shaped (orange) or
/// person-shaped (white) symbol, centred at (cx, cy).
void drawSignal(RgbFrame f, int cx, int cy, {required bool walkLit}) {
  f.fillRect(cx - 12, cy - 15, cx + 12, cy + 15, 15, 15, 15);
  if (walkLit) {
    // Stick figure: head, body, legs.
    f.fillRect(cx - 1, cy - 8, cx + 2, cy - 5, 235, 240, 245);
    f.fillRect(cx - 1, cy - 5, cx + 1, cy + 2, 235, 240, 245);
    f.fillRect(cx - 4, cy - 3, cx + 4, cy - 2, 235, 240, 245);
    f.fillRect(cx - 3, cy + 2, cx - 1, cy + 7, 235, 240, 245);
    f.fillRect(cx + 1, cy + 2, cx + 3, cy + 7, 235, 240, 245);
  } else {
    // Palm with fingers.
    f.fillRect(cx - 4, cy - 2, cx + 4, cy + 6, 250, 120, 20);
    for (var i = 0; i < 4; i++) {
      final x = cx - 4 + i * 2;
      f.fillRect(x, cy - 7, x + 1, cy - 2, 250, 120, 20);
    }
  }
}

void main() {
  test('finds nothing in an empty scene', () {
    expect(detector.detect(street()).observation, FrameObservation.none);
  });

  test('finds a lit hand', () {
    final f = street();
    drawSignal(f, 80, 50, walkLit: false);
    final d = detector.detect(f);
    expect(d.observation, FrameObservation.hand);
    expect(d.centerX, closeTo(0.5, 0.05));
  });

  test('finds a lit walking person', () {
    final f = street();
    drawSignal(f, 40, 50, walkLit: true);
    final d = detector.detect(f);
    expect(d.observation, FrameObservation.walk);
    expect(d.centerX, lessThan(0.35));
  });

  test('ignores bright sky with no dark housing', () {
    final f = street();
    f.fillRect(0, 0, 160, 40, 235, 238, 245);
    expect(detector.detect(f).observation, FrameObservation.none);
  });

  test('ignores a round white lamp against the dark', () {
    final f = RgbFrame.filled(160, 120, 10, 10, 10);
    for (var y = 0; y < 120; y++) {
      for (var x = 0; x < 160; x++) {
        final dx = x - 80, dy = y - 60;
        if (dx * dx + dy * dy <= 25) f.setPixel(x, y, 250, 250, 250);
      }
    }
    expect(detector.detect(f).observation, FrameObservation.none);
  });

  test('a walk sign and a hand in view at once is a conflict', () {
    final f = street();
    drawSignal(f, 40, 50, walkLit: true);
    drawSignal(f, 120, 50, walkLit: false);
    expect(detector.detect(f).observation, FrameObservation.conflict);
  });
}
