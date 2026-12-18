import '../signal/signal_state.dart';

/// Short spoken and on-screen wording for each state. Kept in one place so
/// the wording can be reviewed with testers.
class Messages {
  const Messages._();

  static const String startCamera =
      'Scanning. This is a prototype. Always check traffic yourself.';
  static const String startDemo = 'Demo mode. The signal is simulated.';
  static const String paused = 'Scanning paused.';
  static const String noCamera =
      'The camera is not available. Check that Crosswalk Eyes may use the '
      'camera in your phone settings.';

  /// Short label shown on screen.
  static String label(SignalState state) => switch (state) {
        SignalState.searching => 'Looking for the signal',
        SignalState.walk => 'Walk sign',
        SignalState.flashingDontWalk => "Signal changing, don't start",
        SignalState.dontWalk => "Don't walk",
        SignalState.unknown => "Can't see the signal",
      };

  /// What to say when the state changes to [state].
  static String announce(SignalState state) => switch (state) {
        SignalState.searching => 'Looking for the crossing signal.',
        SignalState.walk => 'Walk sign. Check traffic.',
        SignalState.flashingDontWalk => "Signal changing. Don't start crossing.",
        SignalState.dontWalk => "Don't walk.",
        SignalState.unknown => "Can't see the signal.",
      };

  /// What to say when repeating a state that hasn't changed.
  static String repeat(SignalState state) => switch (state) {
        SignalState.walk => 'Walk sign.',
        _ => announce(state),
      };

  /// Aiming hint from the signal's horizontal position (0 left, 1 right).
  static String? aim(double? targetX) {
    if (targetX == null) return null;
    if (targetX < 0.3) return 'Signal to your left.';
    if (targetX > 0.7) return 'Signal to your right.';
    return null;
  }
}
