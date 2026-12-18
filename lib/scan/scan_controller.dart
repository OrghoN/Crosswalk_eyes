import 'dart:async';

import 'package:flutter/foundation.dart';

import '../feedback/feedback_service.dart';
import '../feedback/messages.dart';
import '../settings/app_settings.dart';
import '../signal/signal_state.dart';
import '../signal/signal_tracker.dart';

/// Connects detections to the tracker and to speech and haptics.
///
/// Frame sources (camera or demo) call [onDetection]. The screen listens for
/// changes to show the current state.
class ScanController extends ChangeNotifier {
  ScanController({
    required this.feedback,
    required this.settings,
    SignalTracker? tracker,
    DateTime Function()? clock,
  })  : tracker = tracker ?? SignalTracker(),
        _clock = clock ?? DateTime.now;

  final FeedbackService feedback;
  final AppSettings settings;
  final SignalTracker tracker;
  final DateTime Function() _clock;

  static const Duration repeatWalkEvery = Duration(seconds: 4);
  static const Duration aimHintEvery = Duration(seconds: 6);
  static const Duration staleFrameLimit = Duration(seconds: 1);

  bool _running = false;
  DateTime? _lastFrame;
  DateTime? _lastAnnounce;
  DateTime? _lastAim;
  Timer? _ticker;

  bool get running => _running;
  SignalState get state => tracker.state;

  /// Start scanning and say so.
  Future<void> start({required bool demo}) async {
    tracker.reset();
    _announced = SignalState.searching;
    _running = true;
    _lastFrame = _clock();
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 500), (_) => tick());
    notifyListeners();
    await _say(demo ? Messages.startDemo : Messages.startCamera);
  }

  /// Stop scanning and say so.
  Future<void> pause() async {
    _running = false;
    _ticker?.cancel();
    _ticker = null;
    tracker.reset();
    _announced = null;
    notifyListeners();
    await _say(Messages.paused);
  }

  /// Feed one frame's result.
  void onDetection(Detection detection) {
    if (!_running) return;
    final now = _clock();
    _lastFrame = now;
    _apply(tracker.update(detection, now), now);
  }

  /// Called twice a second: expires stale state when frames stop arriving,
  /// repeats the walk sign and gives aiming hints.
  void tick() {
    if (!_running) return;
    final now = _clock();
    if (_lastFrame == null || now.difference(_lastFrame!) > staleFrameLimit) {
      _apply(tracker.update(const Detection.none(), now), now);
    }
    final state = tracker.state;
    if (state == SignalState.walk &&
        settings.repeatWalk &&
        _elapsed(_lastAnnounce, now, repeatWalkEvery)) {
      _say(Messages.repeat(state));
    }
    if (settings.aimHints &&
        (state == SignalState.walk || state == SignalState.dontWalk) &&
        _elapsed(_lastAnnounce, now, const Duration(seconds: 2)) &&
        _elapsed(_lastAim, now, aimHintEvery)) {
      final hint = Messages.aim(tracker.targetX);
      if (hint != null) {
        _lastAim = now;
        _say(hint);
      }
    }
  }

  SignalState? _announced;

  void _apply(SignalState state, DateTime now) {
    if (state == _announced) return;
    _announced = state;
    notifyListeners();
    _say(Messages.announce(state));
    if (settings.haptics) feedback.vibrateFor(state);
  }

  bool _elapsed(DateTime? since, DateTime now, Duration limit) =>
      since == null || now.difference(since) >= limit;

  Future<void> _say(String message) {
    _lastAnnounce = _clock();
    return feedback.say(message);
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }
}
