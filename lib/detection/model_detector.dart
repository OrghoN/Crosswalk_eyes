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
    this.cropFractions = const [1.0, 0.5],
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
  /// short side. 1.0 sees the whole width; 0.5 zooms into the middle,
  /// which helps with signals across a wide street.
  final List<double> cropFractions;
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

  Future<Detection> detect(RawFrame frame) {
    final address = _interpreter.address;
    final config = this.config;
    return Isolate.run(() => runModelOnFrame(address, frame, config));
  }

  void close() => _interpreter.close();
}

/// Runs every crop of [frame] through the interpreter at [address] and
/// merges the results into one [Detection]. Runs on a background isolate.
Detection runModelOnFrame(int address, RawFrame frame, ModelConfig config) {
  final interpreter = Interpreter.fromAddress(address, allocated: true);
  final (uw, uh) = uprightSize(frame);
  final found = <LabelledBox>[];

  for (final fraction in config.cropFractions) {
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
