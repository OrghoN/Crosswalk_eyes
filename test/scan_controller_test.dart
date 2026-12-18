import 'package:crosswalk_eyes/detection/demo_signal.dart';
import 'package:crosswalk_eyes/feedback/feedback_service.dart';
import 'package:crosswalk_eyes/feedback/messages.dart';
import 'package:crosswalk_eyes/scan/scan_controller.dart';
import 'package:crosswalk_eyes/settings/app_settings.dart';
import 'package:crosswalk_eyes/signal/signal_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppSettings settings;
  late RecordingFeedbackService feedback;
  late DateTime now;
  late ScanController controller;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = await AppSettings.load();
    feedback = RecordingFeedbackService();
    now = DateTime(2026, 1, 1, 12);
    controller = ScanController(
      feedback: feedback,
      settings: settings,
      clock: () => now,
    );
  });

  tearDown(() => controller.dispose());

  void feed(Detection d, int frames) {
    for (var i = 0; i < frames; i++) {
      now = now.add(const Duration(milliseconds: 200));
      controller.onDetection(d);
    }
  }

  test('announces each state change once, with vibration', () async {
    await controller.start(demo: false);
    expect(feedback.spoken, [Messages.startCamera]);

    feed(const Detection(FrameObservation.hand, confidence: 1), 5);
    feed(const Detection(FrameObservation.walk, confidence: 1), 5);

    expect(feedback.spoken, [
      Messages.startCamera,
      Messages.announce(SignalState.dontWalk),
      Messages.announce(SignalState.walk),
    ]);
    expect(feedback.vibrations, [SignalState.dontWalk, SignalState.walk]);
  });

  test('no vibration when haptics are off', () async {
    settings.haptics = false;
    await controller.start(demo: false);
    feed(const Detection(FrameObservation.hand, confidence: 1), 5);
    expect(feedback.vibrations, isEmpty);
  });

  test('when frames stop arriving, the state expires', () async {
    await controller.start(demo: false);
    feed(const Detection(FrameObservation.walk, confidence: 1), 5);
    expect(controller.state, SignalState.walk);
    now = now.add(const Duration(seconds: 3));
    controller.tick();
    expect(controller.state, SignalState.unknown);
  });

  test('demo signal runs through every state', () async {
    await controller.start(demo: true);
    final seen = <SignalState>{};
    const demo = DemoSignal();
    var t = Duration.zero;
    while (t < const Duration(seconds: 30)) {
      t += const Duration(milliseconds: 200);
      now = now.add(const Duration(milliseconds: 200));
      controller.onDetection(demo.at(t));
      seen.add(controller.state);
    }
    expect(
      seen,
      containsAll([
        SignalState.searching,
        SignalState.dontWalk,
        SignalState.walk,
        SignalState.flashingDontWalk,
      ]),
    );
  });

  test('paused controller ignores frames', () async {
    await controller.start(demo: false);
    await controller.pause();
    feed(const Detection(FrameObservation.hand, confidence: 1), 5);
    expect(controller.state, SignalState.searching);
  });
}
