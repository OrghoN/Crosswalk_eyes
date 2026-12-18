import '../signal/signal_state.dart';
import 'rgb_frame.dart';

/// Finds a pedestrian signal in one upright frame.
///
/// The prototype uses [HeuristicDetector]. A trained on-device model
/// (docs/PLAN.md, section 4.3) will implement this same interface.
abstract class SignalDetector {
  Detection detect(RgbFrame frame);
}
