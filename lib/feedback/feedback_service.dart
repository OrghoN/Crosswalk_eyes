import 'dart:io' show Platform;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../signal/signal_state.dart';

/// Speaks messages and plays vibration patterns.
abstract class FeedbackService {
  /// Whether VoiceOver or TalkBack is on. When it is, messages go through the
  /// screen reader so they use the person's own voice and speed settings.
  bool screenReaderOn = false;

  Future<void> init();
  Future<void> say(String message);
  Future<void> vibrateFor(SignalState state);
  Future<void> setSpeechRate(double rate);
  Future<void> stop();
}

/// The real implementation: flutter_tts, screen reader announcements and
/// system haptics.
class DeviceFeedbackService extends FeedbackService {
  final FlutterTts _tts = FlutterTts();

  @override
  Future<void> init() async {
    try {
      await _tts.awaitSpeakCompletion(false);
      if (Platform.isIOS) {
        // Lower other audio while speaking instead of stopping it.
        await _tts.setIosAudioCategory(
          IosTextToSpeechAudioCategory.playback,
          [
            IosTextToSpeechAudioCategoryOptions.mixWithOthers,
            IosTextToSpeechAudioCategoryOptions.duckOthers,
          ],
        );
      }
    } catch (_) {
      // Speech still works with the default audio settings.
    }
  }

  @override
  Future<void> setSpeechRate(double rate) async {
    try {
      await _tts.setSpeechRate(rate);
    } catch (_) {}
  }

  @override
  Future<void> say(String message) async {
    if (screenReaderOn) {
      // ignore: deprecated_member_use
      await SemanticsService.announce(message, TextDirection.ltr);
      return;
    }
    try {
      await _tts.stop();
      await _tts.speak(message);
    } catch (_) {}
  }

  @override
  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }

  @override
  Future<void> vibrateFor(SignalState state) async {
    switch (state) {
      case SignalState.walk:
        // Three strong pulses.
        for (var i = 0; i < 3; i++) {
          await HapticFeedback.heavyImpact();
          await Future<void>.delayed(const Duration(milliseconds: 150));
        }
      case SignalState.flashingDontWalk:
        // Two light pulses.
        await HapticFeedback.mediumImpact();
        await Future<void>.delayed(const Duration(milliseconds: 250));
        await HapticFeedback.mediumImpact();
      case SignalState.dontWalk:
        // One long buzz.
        await HapticFeedback.vibrate();
      case SignalState.unknown:
        await HapticFeedback.selectionClick();
      case SignalState.searching:
        break;
    }
  }
}

/// Records messages instead of speaking. Used in tests.
class RecordingFeedbackService extends FeedbackService {
  final List<String> spoken = [];
  final List<SignalState> vibrations = [];

  @override
  Future<void> init() async {}

  @override
  Future<void> say(String message) async => spoken.add(message);

  @override
  Future<void> setSpeechRate(double rate) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> vibrateFor(SignalState state) async => vibrations.add(state);
}
