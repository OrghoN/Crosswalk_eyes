import '../signal/signal_state.dart';

/// A simulated signal cycle for trying the app at home: no camera needed.
///
/// Searching, then steady hand, walk, flashing hand (about once a second),
/// steady hand again, and so on.
class DemoSignal {
  const DemoSignal();

  static const Duration searching = Duration(seconds: 3);
  static const Duration dontWalk = Duration(seconds: 6);
  static const Duration walk = Duration(seconds: 7);
  static const Duration flashing = Duration(seconds: 8);

  static final Duration cycle = dontWalk + walk + flashing;

  /// What the "camera" sees [elapsed] after the demo started.
  Detection at(Duration elapsed) {
    if (elapsed < searching) return const Detection.none();
    final t = Duration(
      microseconds: (elapsed - searching).inMicroseconds % cycle.inMicroseconds,
    );
    if (t < dontWalk) return _hand;
    if (t < dontWalk + walk) return _walk;
    final intoFlash = t - dontWalk - walk;
    final lit = (intoFlash.inMilliseconds % 1000) < 500;
    return lit ? _hand : const Detection.none();
  }

  static const Detection _hand = Detection(
    FrameObservation.hand,
    confidence: 1,
    centerX: 0.5,
  );
  static const Detection _walk = Detection(
    FrameObservation.walk,
    confidence: 1,
    centerX: 0.5,
  );
}
