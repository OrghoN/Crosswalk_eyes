import 'package:flutter/material.dart';

import '../feedback/messages.dart';
import '../signal/signal_state.dart';

/// The large status display. Colour is never the only cue: the state is
/// always written out, and screen readers read the same words.
class StatusPanel extends StatelessWidget {
  const StatusPanel({super.key, required this.state, required this.running});

  final SignalState state;
  final bool running;

  @override
  Widget build(BuildContext context) {
    final (Color background, Color foreground) = switch (state) {
      _ when !running => (const Color(0xFF303030), Colors.white),
      SignalState.walk => (const Color(0xFF0B6E2E), Colors.white),
      SignalState.dontWalk => (const Color(0xFFB34700), Colors.white),
      SignalState.flashingDontWalk => (const Color(0xFFFFC107), Colors.black),
      SignalState.searching ||
      SignalState.unknown =>
        (const Color(0xFF303030), Colors.white),
    };
    final text = running ? Messages.label(state) : 'Paused';
    return Semantics(
      container: true,
      label: 'Signal status',
      value: text,
      excludeSemantics: true,
      child: Container(
        width: double.infinity,
        color: background,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.displaySmall?.copyWith(
                color: foreground,
                fontWeight: FontWeight.bold,
              ),
        ),
      ),
    );
  }
}
