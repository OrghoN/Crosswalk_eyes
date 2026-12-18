import 'signal_state.dart';

/// Tuning values for [SignalTracker]. The defaults assume about five frames
/// per second. On slower phones the hold times stretch to cover about one
/// and a half frame gaps (see [SignalTracker]), so a single missed frame
/// doesn't drop the state.
class TrackerConfig {
  const TrackerConfig({
    this.framesToEnterWalk = 4,
    this.framesToEnterDontWalk = 2,
    this.minWalkConfidence = 0.5,
    this.walkHold = const Duration(milliseconds: 700),
    this.lostTimeout = const Duration(milliseconds: 1500),
    this.historyWindow = const Duration(milliseconds: 3000),
    this.minFlashOnsets = 2,
  });

  /// Consecutive confident walk frames needed before saying "walk".
  /// Deliberately stricter than [framesToEnterDontWalk].
  final int framesToEnterWalk;

  /// Consecutive hand frames needed before saying "don't walk".
  final int framesToEnterDontWalk;

  /// Frames below this confidence never count toward "walk".
  final double minWalkConfidence;

  /// How long "walk" survives missed frames before it expires.
  final Duration walkHold;

  /// How long without seeing any signal before the state becomes unknown.
  final Duration lostTimeout;

  /// How far back the tracker looks to detect a flashing hand.
  final Duration historyWindow;

  /// How many times the hand must light up (off to on) within
  /// [historyWindow] to count as flashing.
  final int minFlashOnsets;
}

class _Sample {
  const _Sample(this.time, this.observation, this.confidence);

  final DateTime time;
  final FrameObservation observation;
  final double confidence;
}

/// Turns a stream of per-frame detections into a stable signal state.
///
/// Safety rules (see docs/PLAN.md, section 2):
/// - "walk" needs several confident frames in a row and expires quickly;
/// - any hand or conflicting frame ends "walk" at once;
/// - when the signal can't be seen, the state becomes [SignalState.unknown]
///   instead of repeating an old answer.
///
/// This class is plain Dart with no camera or Flutter dependency, so it can
/// be unit tested with recorded or synthetic sequences.
class SignalTracker {
  SignalTracker({this.config = const TrackerConfig()});

  final TrackerConfig config;

  final List<_Sample> _history = [];
  SignalState _state = SignalState.searching;
  DateTime? _lastSignalSeen;
  DateTime? _lastHandSeen;
  DateTime? _lastWalkSeen;
  double? _targetX;

  /// The current state.
  SignalState get state => _state;

  /// Horizontal position (0 to 1) of the most recently seen signal.
  double? get targetX => _targetX;

  /// When any signal was last seen, or null if none has been seen.
  DateTime? get lastSignalSeen => _lastSignalSeen;

  /// Forget everything and go back to [SignalState.searching].
  void reset() {
    _history.clear();
    _state = SignalState.searching;
    _lastSignalSeen = null;
    _lastHandSeen = null;
    _lastWalkSeen = null;
    _targetX = null;
  }

  /// Feed one frame's detection, taken at [now]. Returns the new state.
  SignalState update(Detection detection, DateTime now) {
    _history.add(_Sample(now, detection.observation, detection.confidence));
    // Drop samples older than the window, but keep the last few so slow
    // phones still have enough frames to judge the frame rate.
    while (_history.length > 5 &&
        now.difference(_history.first.time) > config.historyWindow) {
      _history.removeAt(0);
    }

    switch (detection.observation) {
      case FrameObservation.walk:
        _lastSignalSeen = now;
        _targetX = detection.centerX ?? _targetX;
        if (detection.confidence >= config.minWalkConfidence) {
          _lastWalkSeen = now;
        }
      case FrameObservation.hand:
        _lastSignalSeen = now;
        _lastHandSeen = now;
        _targetX = detection.centerX ?? _targetX;
      case FrameObservation.conflict:
        _lastSignalSeen = now;
      case FrameObservation.none:
        break;
    }

    _state = _decide(now);
    return _state;
  }

  SignalState _decide(DateTime now) {
    final latest = _history.last.observation;

    // Two signals disagree, or the detector isn't sure what it saw.
    if (latest == FrameObservation.conflict) return SignalState.unknown;

    // Walk only after several confident walk frames in a row.
    if (_lastNAre(
      FrameObservation.walk,
      config.framesToEnterWalk,
      minConfidence: config.minWalkConfidence,
    )) {
      return SignalState.walk;
    }

    // Keep "walk" through a brief miss, but never through a hand.
    if (_state == SignalState.walk &&
        latest == FrameObservation.none &&
        _within(_lastWalkSeen, now, config.walkHold)) {
      return SignalState.walk;
    }

    final handRecent = _within(_lastHandSeen, now, config.lostTimeout);

    // Hand lighting up repeatedly: flashing don't walk.
    if (handRecent && _handOnsets() >= config.minFlashOnsets) {
      return SignalState.flashingDontWalk;
    }

    if (_lastNAre(FrameObservation.hand, config.framesToEnterDontWalk)) {
      return SignalState.dontWalk;
    }

    // Hold a don't-walk state through brief misses.
    if (handRecent &&
        (_state == SignalState.dontWalk ||
            _state == SignalState.flashingDontWalk)) {
      return _state;
    }

    if (_lastSignalSeen == null) return SignalState.searching;
    if (_state == SignalState.searching &&
        _within(_lastSignalSeen, now, config.lostTimeout)) {
      return SignalState.searching;
    }
    return SignalState.unknown;
  }

  bool _within(DateTime? time, DateTime now, Duration limit) =>
      time != null && now.difference(time) <= _stretched(limit);

  /// [limit], or one and a half typical frame gaps if that is longer.
  Duration _stretched(Duration limit) {
    final gap = typicalFrameGap;
    if (gap == null) return limit;
    final minimum = gap * 1.5;
    return minimum > limit ? minimum : limit;
  }

  /// The median time between recent frames, or null with fewer than three
  /// frames in the history window.
  Duration? get typicalFrameGap {
    if (_history.length < 3) return null;
    final gaps = [
      for (var i = 1; i < _history.length; i++)
        _history[i].time.difference(_history[i - 1].time),
    ]..sort();
    return gaps[gaps.length ~/ 2];
  }

  bool _lastNAre(
    FrameObservation observation,
    int n, {
    double minConfidence = 0,
  }) {
    if (_history.length < n) return false;
    for (var i = _history.length - n; i < _history.length; i++) {
      final sample = _history[i];
      if (sample.observation != observation) return false;
      if (sample.confidence < minConfidence) return false;
    }
    return true;
  }

  int _handOnsets() {
    var onsets = 0;
    for (var i = 1; i < _history.length; i++) {
      if (_history[i].observation == FrameObservation.hand &&
          _history[i - 1].observation != FrameObservation.hand) {
        onsets++;
      }
    }
    return onsets;
  }
}
