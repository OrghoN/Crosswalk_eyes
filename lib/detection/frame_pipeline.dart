import 'dart:isolate';

import '../signal/signal_state.dart';
import 'heuristic_detector.dart';
import 'raw_frame.dart';

/// Converts and analyses one camera frame. Runs inside a background isolate.
Detection detectRawFrame(RawFrame frame) {
  final rgb = rawToRgb(frame);
  return const HeuristicDetector().detect(rgb);
}

/// Runs [detectRawFrame] on a background isolate so the UI and the screen
/// reader stay responsive.
Future<Detection> detectInBackground(RawFrame frame) =>
    Isolate.run(() => detectRawFrame(frame));
