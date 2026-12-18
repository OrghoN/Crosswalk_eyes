import 'dart:isolate';
import 'dart:typed_data';

import 'package:tflite_flutter/tflite_flutter.dart';

import '../signal/signal_state.dart';
import 'model_input.dart';
import 'raw_frame.dart';
import 'yolo_decoder.dart';

/// Where the trained pedestrian signal model lives in the app bundle.
const String signalModelAsset = 'assets/models/ped_signal.tflite';

/// Thresholds for turning model boxes into one observation per frame.
class ModelConfig {
  const ModelConfig({
    this.inputSize = 640,
    this.scoreThreshold = 0.25,
    this.reportThreshold = 0.35,
    this.conflictThreshold = 0.5,
    this.iouThreshold = 0.45,
    this.cropFractions = const [0.6, 0.3],
    this.slowCropFractions = const [0.4],
    this.slowFrame = const Duration(milliseconds: 900),
  });

  final int inputSize;

  /// Boxes below this are dropped straight away.
  final double scoreThreshold;

  /// A walk or hand box must reach this to count for the frame. The tracker
  /// asks for more (see TrackerConfig.minWalkConfidence) before saying walk.
  final double reportThreshold;

  /// A walk and a hand both at least this sure, in different places, make
  /// the frame a conflict, so the app says it can't read the signal.
  final double conflictThreshold;

  final double iouThreshold;

  /// Square crops looked at in every frame, as fractions of the frame's
  /// short side, centred. The model only finds signals reliably when they
  /// are about 40 pixels tall or more in its 640 input, and a signal across
  /// the street is only about 35 pixels tall in a 2x-zoomed 1080-wide frame.
  /// 0.6 keeps that size (a moderately wide view); 0.3 doubles it, at the
  /// cost of a narrow view that needs the phone pointed at the signal.
  final List<double> cropFractions;

  /// Crops used instead of [cropFractions] when frames take longer than
  /// [slowFrame] on average, as on older or budget phones. The zoomed crop
  /// is kept because signals across the street are the ones that matter.
  final List<double> slowCropFractions;

  /// Average time per frame above which the detector switches to
  /// [slowCropFractions].
  final Duration slowFrame;
}

/// Runs the trained model on camera frames.
///
/// The interpreter is created once; each frame is handled on a background
/// isolate that borrows it by address, so the UI and the screen reader
/// never wait on the model.
class ModelDetector {
  ModelDetector._(this._interpreter, this.config);

  final Interpreter _interpreter;
  final ModelConfig config;

  static Future<ModelDetector> load({
    ModelConfig config = const ModelConfig(),
    int threads = 4,
  }) async {
    final options = InterpreterOptions()..threads = threads;
    final interpreter = await Interpreter.fromAsset(
      signalModelAsset,
      options: options,
    );
    final input = interpreter.getInputTensor(0).shape;
    if (input.length != 4 || input[2] != config.inputSize) {
      interpreter.close();
      throw StateError('Unexpected model input shape $input');
    }
    return ModelDetector._(interpreter, config);
  }

  /// Picks the crops for each frame from how long frames take.
  late final CropScheduler scheduler = CropScheduler(config);

  /// The crops looked at in each frame right now.
  List<double> get cropFractionsInUse => scheduler.fractions;

  Future<Detection> detect(RawFrame frame) async {
    final address = _interpreter.address;
    final config = this.config;
    final fractions = scheduler.fractions;
    final watch = Stopwatch()..start();
    final result = await Isolate.run(
      () => runModelOnFrame(address, frame, config, cropFractions: fractions),
    );
    scheduler.record(watch.elapsedMicroseconds / 1000, fractions.length);
    return result;
  }

  void close() => _interpreter.close();
}

/// Switches to fewer crops per frame when the phone is too slow for all of
/// them.
///
/// Older or budget phones can take a second or more to run the model on
/// every crop. Rather than answer slowly, the app then looks only at
/// [ModelConfig.slowCropFractions]. Once slow mode starts it stays on for the
/// session, so the crops don't flip back and forth.
class CropScheduler {
  CropScheduler(this.config);

  final ModelConfig config;

  /// Frames ignored at the start while the model warms up.
  static const int warmUpFrames = 2;

  int _seen = 0;
  double? _averageMs;
  bool _slow = false;

  /// Smoothed estimate of how long a frame with every crop takes, in
  /// milliseconds. Null until the first frame.
  double? get averageFullFrameMs => _averageMs;

  /// True once frames have been too slow for every crop.
  bool get slowMode => _slow;

  /// The crops to use for the next frame.
  List<double> get fractions =>
      _slow ? config.slowCropFractions : config.cropFractions;

  /// Records a frame that took [ms] milliseconds for [crops] crops.
  void record(double ms, int crops) {
    if (crops <= 0) return;
    // The first frames include start-up work, so they don't count.
    if (_seen++ < warmUpFrames) return;
    final full = ms * config.cropFractions.length / crops;
    _averageMs = _averageMs == null ? full : _averageMs! * 0.7 + full * 0.3;
    if (!_slow && _averageMs! > config.slowFrame.inMilliseconds) _slow = true;
  }
}

/// Runs every crop of [frame] through the interpreter at [address] and
/// merges the results into one [Detection]. Runs on a background isolate.
Detection runModelOnFrame(
  int address,
  RawFrame frame,
  ModelConfig config, {
  List<double>? cropFractions,
}) {
  final interpreter = Interpreter.fromAddress(address, allocated: true);
  final (uw, uh) = uprightSize(frame);
  final found = <LabelledBox>[];

  for (final fraction in cropFractions ?? config.cropFractions) {
    final crop = fraction >= 1.0
        ? Crop.centreSquare(uw, uh)
        : Crop.centreSquare(uw, uh, fraction: fraction);
    final lb = Letterbox(crop, config.inputSize);
    final input = buildModelInput(frame, lb);
    interpreter.getInputTensor(0).data = input.buffer.asUint8List();
    interpreter.invoke();
    final raw = interpreter.getOutputTensor(0).data;
    final view = ByteData.sublistView(raw);
    final output = Float32List(raw.lengthInBytes ~/ 4);
    for (var i = 0; i < output.length; i++) {
      output[i] = view.getFloat32(i * 4, Endian.little);
    }
    for (final b in decodeYolo(
      output,
      inputSize: config.inputSize.toDouble(),
      scoreThreshold: config.scoreThreshold,
      iouThreshold: config.iouThreshold,
    )) {
      found.add(
        LabelledBox(
          b.cls == SignalClass.walk
              ? FrameObservation.walk
              : FrameObservation.hand,
          b.score,
          lb.toNorm(b.x1, b.y1, b.x2, b.y2, uw, uh),
        ),
      );
    }
  }
  return mergeBoxes(found, config);
}

/// Turns boxes from all crops into one observation.
///
/// The same signal often shows up in both the wide and the zoomed crop;
/// overlapping boxes are merged, keeping the most confident. Then:
/// a confident walk and a confident hand in different places is a conflict;
/// otherwise the most confident symbol wins if it is sure enough.
Detection mergeBoxes(List<LabelledBox> boxes, ModelConfig config) {
  final sorted = [...boxes]..sort((a, b) => b.score.compareTo(a.score));
  final kept = <LabelledBox>[];
  for (final b in sorted) {
    if (kept.every((k) => k.box.iou(b.box) < config.iouThreshold)) {
      kept.add(b);
    }
  }

  LabelledBox? best(FrameObservation o) {
    for (final b in kept) {
      if (b.observation == o) return b;
    }
    return null;
  }

  final walk = best(FrameObservation.walk);
  final hand = best(FrameObservation.hand);

  if (walk != null &&
      hand != null &&
      walk.score >= config.conflictThreshold &&
      hand.score >= config.conflictThreshold) {
    final top = walk.score >= hand.score ? walk : hand;
    return Detection(
      FrameObservation.conflict,
      confidence: top.score,
      centerX: top.box.centerX,
      centerY: top.box.centerY,
      boxes: kept,
    );
  }

  final top = kept.isEmpty ? null : kept.first;
  if (top == null || top.score < config.reportThreshold) {
    return Detection(FrameObservation.none, boxes: kept);
  }
  return Detection(
    top.observation,
    confidence: top.score,
    centerX: top.box.centerX,
    centerY: top.box.centerY,
    boxes: kept,
  );
}
