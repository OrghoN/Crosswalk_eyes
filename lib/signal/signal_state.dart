import 'norm_box.dart';

export 'norm_box.dart';

/// What the app currently believes the pedestrian signal shows.
enum SignalState {
  /// Scanning has started but no signal has been seen yet.
  searching,

  /// Steady walking person: the walk interval.
  walk,

  /// Flashing upraised hand: crossing time is ending, don't start.
  flashingDontWalk,

  /// Steady upraised hand.
  dontWalk,

  /// A signal was seen before but can't be read now
  /// (lost, blocked, or two signals disagree).
  unknown,
}

/// What a detector saw in a single camera frame.
enum FrameObservation {
  /// A lit walking person.
  walk,

  /// A lit upraised hand.
  hand,

  /// No pedestrian signal found.
  none,

  /// A walking person and a hand were both found, so the frame can't be
  /// trusted.
  conflict,
}

/// The result of running a detector on one frame.
class Detection {
  const Detection(
    this.observation, {
    this.confidence = 0,
    this.centerX,
    this.centerY,
    this.boxes = const [],
  });

  const Detection.none()
    : observation = FrameObservation.none,
      confidence = 0,
      centerX = null,
      centerY = null,
      boxes = const [];

  final FrameObservation observation;

  /// How sure the detector is, from 0 to 1.
  final double confidence;

  /// Horizontal position of the signal in the frame, 0 (left) to 1 (right).
  final double? centerX;

  /// Vertical position of the signal in the frame, 0 (top) to 1 (bottom).
  final double? centerY;

  /// Everything the detector found, for the on-screen test overlay.
  final List<LabelledBox> boxes;

  @override
  String toString() =>
      'Detection($observation, confidence: ${confidence.toStringAsFixed(2)})';
}

/// One thing a detector found: which symbol, how sure, and where.
class LabelledBox {
  const LabelledBox(this.observation, this.score, this.box);

  /// [FrameObservation.walk] or [FrameObservation.hand].
  final FrameObservation observation;
  final double score;
  final NormBox box;
}
